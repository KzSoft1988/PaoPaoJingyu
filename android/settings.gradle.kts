pluginManagement {
    val flutterSdkPath = run {
        // 优先使用环境变量（ASCII 路径），避免中文 local.properties 在 GBK 编码下乱码
        System.getenv("FLUTTER_ROOT")
            ?: run {
                val properties = java.util.Properties()
                file("local.properties").inputStream().use { properties.load(it) }
                properties.getProperty("flutter.sdk")
                    ?: throw GradleException("Flutter SDK not found.")
            }
    }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "9.1.1" apply false
    id("org.jetbrains.kotlin.android") version "2.4.20" apply false
}

include(":app")
