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
// Purane plugins (jaise agora_rtc_engine) compileSdk 31 par atke hain, jabki naye
// androidx libraries 34+ maangti hain. Sab plugin modules ko compileSdk 36 par chalao.
// Ye block evaluationDependsOn se PEHLE hi rehna chahiye.
subprojects {
    val forceCompileSdk = {
        val androidExt = extensions.findByName("android")
        if (androidExt != null && project.name != "app") {
            try {
                androidExt.javaClass
                    .getMethod("compileSdkVersion", Int::class.javaPrimitiveType)
                    .invoke(androidExt, 36)
            } catch (e: Exception) {
                logger.warn("compileSdk not changed for ${project.name}: ${e.message}")
            }
        }
    }
    if (state.executed) forceCompileSdk() else afterEvaluate { forceCompileSdk() }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
