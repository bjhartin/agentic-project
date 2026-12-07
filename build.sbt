ThisBuild / scalaVersion := "3.3.4"
ThisBuild / organization := "com.bjhartin"
ThisBuild / version      := "0.1.0-SNAPSHOT"

ThisBuild / scalacOptions ++= Seq("-deprecation", "-feature", "-Wunused:all", "-Wvalue-discard")

// Models and Arbitraries are generated from contracts/openapi/*.yaml at build time (never committed); see codegen/openapi.
val openApiSpec     = "contracts/openapi/orders.yaml"
val openApiBasePkg  = "com.bjhartin.orders"

def openApiSettings(templates: String) = Seq(
  openApiInputSpec        := openApiSpec,
  openApiGeneratorName    := "scala-http4s",
  openApiTemplateDir      := s"codegen/openapi/$templates",
  openApiOutputDir        := sourceManaged.value.getPath,
  openApiModelPackage     := s"$openApiBasePkg.models",
  openApiAdditionalProperties := Map("packageName" -> openApiBasePkg),
  openApiGlobalProperties := Map("models" -> "", "supportingFiles" -> "package.scala"),
  openApiTypeMappings     := Map("DateTime" -> "java.time.Instant", "Date" -> "java.time.LocalDate", "UUID" -> "java.util.UUID", "number" -> "Double"),
  openApiValidateSpec     := SettingDisabled,
  openApiGenerateApiTests := SettingDisabled,
  openApiGenerateModelTests := SettingDisabled
)

lazy val root = (project in file("."))
  .enablePlugins(OpenApiGeneratorPlugin)
  .settings(
    name := "agentic-project",
    libraryDependencies ++= Seq(
      "org.typelevel" %% "cats-effect"    % "3.5.7",
      "co.fs2"        %% "fs2-core"       % "3.11.0",
      "io.circe"      %% "circe-core"     % "0.14.10",
      "io.circe"      %% "circe-parser"   % "0.14.10",
      "org.typelevel" %% "log4cats-slf4j" % "2.7.0",
      "org.scalatest"     %% "scalatest"                       % "3.2.19" % Test,
      "org.scalatestplus" %% "scalacheck-1-18"                 % "3.2.19.0" % Test,
      "org.typelevel"     %% "cats-effect-testing-scalatest"   % "1.6.0"  % Test,
      "org.typelevel"     %% "scalacheck-effect"               % "1.0.4"  % Test,
      "org.scalameta" %% "munit"             % "1.0.3" % Test,
      "org.typelevel" %% "munit-cats-effect" % "2.0.0" % Test
    ),
    run / fork := true,
    inConfig(Compile)(OpenApiGeneratorPlugin.projectSettings ++ openApiSettings("models")),
    inConfig(Test)(OpenApiGeneratorPlugin.projectSettings ++ openApiSettings("arbitraries")),
    Compile / sourceGenerators += Def.task {
      (Compile / openApiGenerate).value
      ((Compile / sourceManaged).value / "src" / "main" / "scala" ** "*.scala").get
    }.taskValue,
    Test / sourceGenerators += Def.task {
      (Test / openApiGenerate).value
      ((Test / sourceManaged).value / "src" / "main" / "scala" ** "*.scala").get
    }.taskValue
  )
