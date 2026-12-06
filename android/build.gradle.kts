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
subprojects {
    project.evaluationDependsOn(":app")
}

subprojects {
    if (name != "app") {
        tasks.withType(org.jetbrains.kotlin.gradle.tasks.KotlinCompile::class.java).configureEach {
            compilerOptions {
                jvmTarget.set(
                    project.provider {
                        val javaTarget = project.tasks
                            .withType(JavaCompile::class.java)
                            .firstOrNull()
                            ?.targetCompatibility
                        val target = when (javaTarget) {
                            "8" -> "1.8"
                            null, "" -> "17"
                            else -> javaTarget
                        }
                        org.jetbrains.kotlin.gradle.dsl.JvmTarget.fromTarget(target)
                    }
                )
            }
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
