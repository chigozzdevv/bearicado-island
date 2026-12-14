plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.compose.compiler)
}

fun stringConstant(value: String): String = "\"" + value.replace("\\", "\\\\").replace("\"", "\\\"") + "\""

val godotBinary = providers.gradleProperty("bearricadeGodot")
    .orElse(providers.environmentVariable("GODOT_BIN"))
    .orElse("godot")
val godotProject = rootProject.file("../game")
val gameVersion = providers.fileContents(rootProject.layout.projectDirectory.file("../game/project.godot"))
    .asText.map { contents ->
        contents.lineSequence().first { it.startsWith("config/version=") }
            .substringAfter('=').trim().removeSurrounding("\"")
    }.get()
val gameVersionCode = gameVersion.split('.').map(String::toInt).let { parts ->
    require(parts.size == 3 && parts[0] in 0..2099 && parts[1] in 0..999 && parts[2] in 0..999)
    parts[0] * 1_000_000 + parts[1] * 1000 + parts[2]
}
val islandConfig = file(System.getProperty("user.home") + "/.android/bearicado-island")
val widgetArt = tasks.register<Copy>("widgetArt") {
    from(godotProject.resolve("assets/menu/loading.png"))
    into(layout.buildDirectory.dir("generated/widget/drawable-nodpi"))
    rename { "bearicado.png" }
}
val gameAssets = layout.buildDirectory.dir("generated/gameAssets")
val gameArchive = layout.buildDirectory.file("godot/game.zip")

android {
    namespace = "com.bearricade.app"
    compileSdk = 36

    defaultConfig {
        applicationId = "com.bearricade.app"
        minSdk = 26
        targetSdk = 36
        versionCode = gameVersionCode
        versionName = gameVersion
        val backendUrl = providers.gradleProperty("bearricadeBackend").orElse("https://bearicado.termbook.xyz").get().trimEnd('/')
        val identityUrl = providers.gradleProperty("bearricadeIdentity").orElse("").get()
        buildConfigField("String", "BACKEND_URL", stringConstant(backendUrl))
        buildConfigField("String", "IDENTITY_URL", stringConstant(identityUrl))
        val firebase = providers.gradleProperty("islandFirebase").orNull
            ?: islandConfig.resolve("client.json").takeIf { it.isFile }?.absolutePath
        if (firebase != null) {
            val settings = groovy.json.JsonSlurper().parse(file(firebase)) as Map<*, *>
            val project = settings["project_info"] as Map<*, *>
            val client = (settings["client"] as List<*>).filterIsInstance<Map<*, *>>().first {
                val info = it["client_info"] as Map<*, *>
                (info["android_client_info"] as Map<*, *>)["package_name"] == "com.bearricade.app"
            }
            resValue("string", "google_app_id", (client["client_info"] as Map<*, *>)["mobilesdk_app_id"].toString())
            resValue("string", "gcm_defaultSenderId", project["project_number"].toString())
            resValue("string", "project_id", project["project_id"].toString())
            resValue("string", "google_api_key", ((client["api_key"] as List<*>).first() as Map<*, *>)["current_key"].toString())
        }
        ndk { abiFilters += "arm64-v8a" }
    }
    val islandSigner = if (islandConfig.resolve("app.p12").isFile && islandConfig.resolve("access").isFile) {
        signingConfigs.create("island") {
            storeFile = islandConfig.resolve("app.p12")
            storePassword = islandConfig.resolve("access").readText().trim()
            keyAlias = "bearicado"
            keyPassword = storePassword
            storeType = "PKCS12"
        }
    } else null
    buildTypes {
        release {
            signingConfig = islandSigner
            isMinifyEnabled = false
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    buildFeatures {
        compose = true
        buildConfig = true
        resValues = true
    }
    sourceSets.getByName("main").res.directories.add(layout.buildDirectory.dir("generated/widget").get().asFile.path)
    sourceSets.getByName("main").assets.directories.add(gameAssets.get().asFile.path)
    // Godot loads its imported assets from the hidden .godot directory.
    androidResources.noCompress += listOf("ctex", "scn", "res")
    androidResources.ignoreAssetsPattern = "!.svn:!.git:!.gitignore:!.ds_store:!*.scc:<dir>_*:!CVS:!thumbs.db:!picasa.ini:!*~"
}

val packGame by tasks.registering(Exec::class) {
    description = "Export Bearicado Island’s Godot project into the Android assets."
    inputs.files(fileTree(godotProject) { exclude(".godot/**") })
    inputs.property("godotBinary", godotBinary)
    outputs.file(gameArchive)
    workingDir(godotProject)
    doFirst {
        gameArchive.get().asFile.parentFile.mkdirs()
        commandLine(godotBinary.get(), "--headless", "--log-file",
            layout.buildDirectory.file("godot.log").get().asFile.absolutePath,
            "--path", godotProject.absolutePath, "--export-pack", "Android", gameArchive.get().asFile.absolutePath)
    }
}

val geometry = layout.buildDirectory.file("godot/geometry.res")
val prepareGeometry by tasks.registering(Exec::class) {
    dependsOn(packGame)
    val script = rootProject.file("../tools/android/geometry.gd")
    inputs.files(gameArchive, script, script.resolveSibling("wardrobe.gd"))
    outputs.file(geometry)
    workingDir(godotProject)
    doFirst {
        commandLine(godotBinary.get(), "--headless", "--log-file",
            layout.buildDirectory.file("geometry.log").get().asFile.absolutePath,
            "--path", godotProject.absolutePath, "--script", script.absolutePath,
            "--", geometry.get().asFile.absolutePath)
    }
}

val prepareGameAssets by tasks.registering(Sync::class) {
    dependsOn(prepareGeometry)
    from(geometry)
    from({ zipTree(gameArchive.get().asFile) })
    into(gameAssets)
}

tasks.named("preBuild") { dependsOn(prepareGameAssets, widgetArt) }

dependencies {
    implementation(platform(libs.androidx.compose.bom))
    implementation(libs.androidx.activity.compose)
    implementation(libs.androidx.compose.material3)
    implementation(libs.androidx.fragment)
    implementation(libs.androidx.lifecycle)
    implementation(libs.coroutines.android)
    implementation(libs.godot)
    implementation(libs.mwa)
    implementation("com.google.firebase:firebase-messaging:25.0.1")
    implementation(libs.multimult)
    implementation(libs.bcprov)
    testImplementation(libs.junit)
}
