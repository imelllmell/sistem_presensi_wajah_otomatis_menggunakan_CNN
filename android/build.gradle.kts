allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
// PATCH_COMPILESDK: paksa semua plugin memakai compileSdk >= 36 (plugin lama memakai 33 -> checkDebugAarMetadata gagal).
subprojects {
    fun paksaCompileSdk() {
        if (name == "app") return
        val ext = extensions.findByName("android") ?: return
        try {
            val saatIni = try {
                ext.javaClass.getMethod("getCompileSdk").invoke(ext) as? Int
            } catch (e: Exception) {
                null
            }
            if (saatIni == null || saatIni < 36) {
                ext.javaClass.getMethod("setCompileSdk", Int::class.javaObjectType).invoke(ext, 36)
            }
        } catch (e: Exception) {
            logger.warn("Tidak dapat menaikkan compileSdk untuk $name: ${e.message}")
        }
    }
    if (state.executed) paksaCompileSdk() else afterEvaluate { paksaCompileSdk() }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
