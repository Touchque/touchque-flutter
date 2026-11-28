allprojects {
    repositories {
        // Opt-in, for working on the native SDK: TOUCHQUE_ANDROID_MAVEN_LOCAL=true uses the
        // com.touchque:touchque-android you published with `./gradlew :touchque:publishToMavenLocal`
        // in a clone of https://github.com/Touchque/touchque-android (see CONTRIBUTING.md).
        if (providers.environmentVariable("TOUCHQUE_ANDROID_MAVEN_LOCAL").orNull == "true") {
            mavenLocal {
                content { includeGroup("com.touchque") }
            }
        }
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
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
