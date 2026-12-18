package vn.wholewell.app

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.util.Log
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

/**
 * Chuyển các lần bấm "Đã uống" sang Dart để ghi (đặc tả notification-log-dose, ADR 0016): app đang có giao diện thì app
 * lấy việc qua Pigeon; app đã đóng thì mở một Flutter engine không giao diện chạy `reminderLogMain`. Quá hạn mà chưa có
 * kết quả thì báo chưa ghi được. Mọi hàm gọi trên luồng chính.
 */
object ReminderLogRunner {
    private const val TAG = "ReminderLogRunner"
    private const val ENTRYPOINT = "reminderLogMain"

    private val queue = ReminderLogQueue()
    private val handler = Handler(Looper.getMainLooper())
    private val main = CoroutineScope(Dispatchers.Main)
    private val finishers = HashMap<Long, () -> Unit>()
    private val idleWaiters = ArrayList<CompletableDeferred<Unit>>()
    private var app: ReminderFlutterApi? = null
    private var background: FlutterEngine? = null

    /**
     * Nhận một lần bấm; [finish] được gọi đúng một lần, khi có kết quả hoặc quá hạn (trả PendingResult). [water]: lần
     * bấm ở thông báo uống nước.
     */
    fun submit(
        context: Context,
        day: String,
        timeOfDayMinutes: Int,
        scheduleIds: List<Int>,
        water: WaterLogTarget? = null,
        fromWidget: Boolean = false,
        finish: () -> Unit,
    ) {
        val ctx = context.applicationContext
        val job = queue.add(day, timeOfDayMinutes, scheduleIds, System.currentTimeMillis(), water, fromWidget)
        finishers[job.id] = finish
        handler.postDelayed({ expire(ctx, job.id) }, ReminderLogic.LOG_TIMEOUT_MILLIS)
        dispatch(ctx)
    }

    /** Engine có giao diện đã nối kênh: từ giờ app lấy việc. */
    fun attachApp(api: ReminderFlutterApi) {
        app = api
    }

    /** Engine có giao diện sắp bị hủy: việc còn chờ chuyển sang chạy nền. */
    fun detachApp(context: Context, api: ReminderFlutterApi) {
        if (app !== api) return
        app = null
        if (queue.waitingIds().isNotEmpty()) dispatch(context.applicationContext)
    }

    fun take(): ReminderLogJob? = queue.take()

    fun complete(context: Context, id: Long, result: PbReminderLogResult, confirmCount: Int) {
        val (job, notice) = queue.complete(id, result, confirmCount) ?: return
        val ctx = context.applicationContext
        val water = job.water
        if (water != null) {
            when (notice) {
                LogNotice.CLOSE -> WaterReminderScheduler.closeNotice(ctx, water)
                LogNotice.CONFIRM -> WaterReminderScheduler.confirmLogged(ctx, water)
                LogNotice.NOT_LOGGED, LogNotice.EXPIRED_BOX ->
                    WaterReminderScheduler.showNotLogged(ctx, job.timeOfDayMinutes, water)
                LogNotice.KEEP -> Unit
            }
            finishers.remove(id)?.invoke()
            return
        }
        when (notice) {
            LogNotice.CLOSE -> ReminderScheduler.cancelNotice(ctx, job.timeOfDayMinutes)
            LogNotice.CONFIRM -> ReminderScheduler.showLoggedToast(ctx, job.timeOfDayMinutes, confirmCount)
            LogNotice.NOT_LOGGED -> ReminderScheduler.showNotLoggedNotice(ctx, job, expiredBox = false)
            LogNotice.EXPIRED_BOX -> ReminderScheduler.showNotLoggedNotice(ctx, job, expiredBox = true)
            LogNotice.KEEP -> Unit
        }
        finishers.remove(id)?.invoke()
    }

    /** Chờ phần chạy nền xong (trả ngay khi không chạy): app mở đúng lúc đó mới mở CSDL sau. */
    suspend fun waitForBackground() {
        if (background == null) return
        val done = CompletableDeferred<Unit>()
        idleWaiters.add(done)
        done.await()
    }

    /** Phần chạy nền hết việc, đã đóng CSDL. true: vừa có thêm yêu cầu, làm tiếp; false: đóng engine. */
    fun finishBackground(): Boolean {
        if (queue.waitingIds().isNotEmpty()) return true
        val engine = background ?: return false
        background = null
        idleWaiters.forEach { it.complete(Unit) }
        idleWaiters.clear()
        // Trả lời Dart xong mới hủy engine.
        handler.post { engine.destroy() }
        return false
    }

    private fun expire(context: Context, id: Long) {
        val job = queue.expire(id) ?: return
        val water = job.water
        if (water != null) {
            WaterReminderScheduler.showNotLogged(context, job.timeOfDayMinutes, water)
        } else {
            ReminderScheduler.showNotLoggedNotice(context, job, expiredBox = false)
        }
        finishers.remove(id)?.invoke()
    }

    private fun dispatch(context: Context) {
        // Phần chạy nền đang chạy sẽ tự lấy trước khi đóng.
        if (background != null) return
        val api = app
        if (api == null) {
            startBackground(context)
            return
        }
        main.launch {
            try {
                api.onLogRequestsPending()
            } catch (_: Exception) {
                // Dart chưa nghe: app tự lấy khi nạp xong nhật ký, không thì quá hạn.
            }
        }
    }

    private fun startBackground(context: Context) {
        var engine: FlutterEngine? = null
        try {
            val loader = FlutterInjector.instance().flutterLoader()
            loader.startInitialization(context)
            loader.ensureInitializationComplete(context, null)
            val started = FlutterEngine(context)
            engine = started
            val messenger = started.dartExecutor.binaryMessenger
            ReminderHostApi.setUp(
                messenger,
                ReminderScheduler(context, null, ReminderFlutterApi(messenger), background = true),
            )
            background = started
            started.dartExecutor.executeDartEntrypoint(
                DartExecutor.DartEntrypoint(loader.findAppBundlePath(), ENTRYPOINT),
            )
        } catch (e: Exception) {
            Log.w(TAG, "Không mở được engine ghi nền", e)
            background = null
            engine?.destroy()
            // Không chạy được phần Dart: báo ngay mọi yêu cầu đang chờ.
            queue.waitingIds().forEach { expire(context, it) }
        }
    }
}
