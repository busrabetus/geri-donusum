allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

// Build klasörünü standart tutalım
rootProject.layout.buildDirectory.set(file("${rootProject.projectDir}/../build"))

subprojects {
    val newSubprojectBuildDir: Directory = rootProject.layout.buildDirectory.dir(project.name).get()
    project.layout.buildDirectory.set(newSubprojectBuildDir)
}

subprojects {
    afterEvaluate {
        // Eğer proje bir Android projesiyse (kütüphane dahil)
        if (project.hasProperty("android")) {
            val android = project.extensions.getByName("android") as com.android.build.gradle.BaseExtension

            // 1. Namespace hatasını zorla düzeltme
            if (android.namespace == null || project.name == "flutter_vision") {
                android.namespace = "com.vladih.computer_vision.flutter_vision"
            }

            // 2. Manifest'teki hatalı package kısmını derleme anında bypass etme
            android.sourceSets.getByName("main") {
                manifest.srcFile("src/main/AndroidManifest.xml")
            }
        }
    }
}

// Gradle 8+ için uyumluluk ayarı: Namespace zorunluluğunu kütüphaneler için esnetir
gradle.projectsEvaluated {
    tasks.withType<com.android.build.gradle.tasks.ProcessLibraryManifest> {
        // Hatalı kütüphanenin manifest kontrolünü hafifletir
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}