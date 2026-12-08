import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Khóa ký bản phát hành (ADR 0014): CI đọc biến môi trường từ secrets; máy dev đọc android/key.properties
// (không commit, xem .gitignore). Thiếu khóa thì bản release ký bằng khóa debug như trước, chỉ để thử ở máy;
// release.yml chặn việc phát hành khi thiếu khóa.
val keyProps = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}
fun releaseKey(name: String, env: String): String? = System.getenv(env) ?: keyProps.getProperty(name)
val releaseStoreFile = releaseKey("storeFile", "WW_KEYSTORE_PATH")
val hasReleaseKey = releaseStoreFile != null && file(releaseStoreFile).exists()

// ABI đóng gói = đúng ABI mà Flutter build libflutter.so, libapp.so (`-Ptarget-platform`: android-arm64 ở release.yml
// và lệnh build bản prod, android-x64 khi chạy máy ảo). Plugin Flutter tự đặt abiFilters đủ cả ba ABI ngay khi áp
// dụng, nên dòng `abiFilters += "arm64-v8a"` trước đây không có tác dụng: APK prod arm64 vẫn mang thư viện gốc của
// ML Kit cho armeabi-v7a và x86_64 (~26 MiB) mà không có libflutter.so cho hai ABI đó; máy chỉ chạy 32 bit cài được
// rồi lỗi ngay khi mở (rà soát 09/12/2026). Khi tách APK theo ABI (--split-per-abi) thì để Flutter tự cấu hình.
val flutterAbis = mapOf("android-arm" to "armeabi-v7a", "android-arm64" to "arm64-v8a", "android-x64" to "x86_64")
val targetAbis = findProperty("target-platform")?.toString()?.split(",")?.mapNotNull { flutterAbis[it.trim()] }.orEmpty()
val splitPerAbi = findProperty("split-per-abi")?.toString()?.toBoolean() ?: false

android {
    namespace = "vn.wholewell.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "vn.wholewell.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // API 28: khóa CSDL dùng setUnlockedDeviceRequired (docs/specs/encrypted-db.md).
        minSdk = 28
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        if (targetAbis.isNotEmpty() && !splitPerAbi) {
            ndk {
                abiFilters.clear()
                abiFilters += targetAbis
            }
        }
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                storeFile = file(releaseStoreFile!!)
                storePassword = releaseKey("storePassword", "WW_KEYSTORE_PASSWORD")
                keyAlias = releaseKey("keyAlias", "WW_KEY_ALIAS")
                keyPassword = releaseKey("keyPassword", "WW_KEY_PASSWORD")
            }
        }
    }

    // Flavor (ADR 0012): dev có app id riêng nên dữ liệu, khóa Keystore riêng, cài song song với bản thật.
    // Đăng nhập Google Drive ở bản dev cần Android OAuth client riêng trong cùng dự án Google Cloud.
    buildFeatures {
        resValues = true
    }
    // Bước "lint vital" khi build release sập trong chính công cụ lint (NoSuchMethodError ở JavaDocParser khi
    // đọc mã nguồn plugin image_picker_android, CI 28/11/2026), không phải lỗi của app. App không dựa vào bước
    // này: Kotlin của app có test JVM riêng (testProdDebugUnitTest).
    lint {
        checkReleaseBuilds = false
    }
    flavorDimensions += "env"
    productFlavors {
        create("dev") {
            dimension = "env"
            applicationIdSuffix = ".dev"
            resValue("string", "app_name", "WholeWell Dev")
        }
        create("prod") {
            dimension = "env"
            resValue("string", "app_name", "WholeWell")
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseKey) signingConfigs.getByName("release") else signingConfigs.getByName("debug")
            isMinifyEnabled = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    // Gemini Nano on-device qua Android AICore (tự fallback về OCR nếu máy không hỗ trợ).
    implementation("com.google.mlkit:genai-prompt:1.0.0-beta5")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.8.1")
    // Test JVM cho quy tắc kho khóa (DbKeyRules).
    testImplementation("junit:junit:4.13.2")
}
