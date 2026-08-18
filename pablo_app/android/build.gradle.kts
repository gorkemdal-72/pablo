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
    val applyNamespaceFix: (org.gradle.api.Project) -> Unit = { proj ->
        val androidExt = proj.extensions.findByName("android")
        if (androidExt != null) {
            val namespaceMethod = androidExt.javaClass.methods.find { it.name == "getNamespace" }
            if (namespaceMethod != null) {
                val currentNamespace = namespaceMethod.invoke(androidExt)
                if (currentNamespace == null) {
                    val manifest = proj.file("src/main/AndroidManifest.xml")
                    if (manifest.exists()) {
                        val text = manifest.readText()
                        val match = Regex("package=\"([^\"]+)\"").find(text)
                        val pkg = match?.groupValues?.get(1)
                        if (pkg != null) {
                            val setNamespaceMethod = androidExt.javaClass.methods.find { it.name == "setNamespace" }
                            setNamespaceMethod?.invoke(androidExt, pkg)
                        }
                    }
                }
            }
        }
    }

    if (project.state.executed) {
        applyNamespaceFix(project)
    } else {
        project.afterEvaluate {
            applyNamespaceFix(project)
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
