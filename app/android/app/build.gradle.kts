plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "dev.pagewalker.pagewalker"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "dev.pagewalker.pagewalker"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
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

// Build the same parser as Windows using the NDK toolchain bundled with this SDK.
val root = rootProject.projectDir.parentFile.parentFile
val ndkBin = androidComponents.sdkComponents.ndkDirectory.map { ndk ->
    val host = when {
        System.getProperty("os.name").startsWith("Windows") -> "windows-x86_64"
        System.getProperty("os.name").startsWith("Mac") -> "darwin-x86_64"
        else -> "linux-x86_64"
    }
    ndk.dir("toolchains/llvm/prebuilt/$host/bin").asFile
}
val targets = mapOf(
    "arm64-v8a" to "aarch64-linux-android",
    "armeabi-v7a" to "armv7-linux-androideabi",
    "x86_64" to "x86_64-linux-android"
)
val nativeLibs = layout.buildDirectory.dir("pagewalkerJni")
android.sourceSets.getByName("main").jniLibs.srcDir(nativeLibs.get().asFile)
val compileRust = tasks.register("compilePageWalker") {
    inputs.files(root.resolve("Cargo.lock"),root.resolve("Cargo.toml"))
    inputs.dir(root.resolve("src"))
    outputs.dir(nativeLibs)
    doLast {
        for ((abi, triple) in targets) {
            val clang = triple.replace("armv7-", "armv7a-") + "24-clang" +
                if (System.getProperty("os.name").startsWith("Windows")) ".cmd" else ""
            val process = ProcessBuilder("cargo", "build", "--lib", "--release", "--locked",
                "--target", triple, "--target-dir", root.resolve("target").absolutePath)
                .directory(root).redirectErrorStream(true)
            process.environment()["CARGO_TARGET_" + triple.uppercase().replace('-', '_') + "_LINKER"] =
                ndkBin.get().resolve(clang).absolutePath
            val child = process.start()
            child.inputStream.bufferedReader().useLines { lines -> lines.forEach { logger.lifecycle(it) } }
            check(child.waitFor() == 0) { "Rust build failed for $triple" }
            val lib = "libpagewalker_core.so"
            root.resolve("target/$triple/release/$lib").copyTo(
                nativeLibs.get().file("$abi/$lib").asFile, overwrite = true)
        }
    }
}
tasks.named("preBuild") { dependsOn(compileRust) }
