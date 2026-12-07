ThisBuild / scalaVersion := "3.3.4"
ThisBuild / organization := "com.bjhartin"
ThisBuild / version      := "0.1.0-SNAPSHOT"

// sbt-tpolecat supplies the scalac flags (fatal warnings when SBT_TPOLECAT_CI=true, as in checks.sh).
// WartRemover bans the impure/unsafe constructs; generated sources are excluded.
ThisBuild / wartremoverErrors ++= Seq(Wart.Var, Wart.Null, Wart.Throw, Wart.Return, Wart.AsInstanceOf, Wart.IsInstanceOf, Wart.MutableDataStructures)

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

// Runs the generator, then formats its output with the project scalafmt config (best effort) so it reads like hand-written code.
def generatedSources(config: Configuration, generate: TaskKey[Seq[File]]) = Def.task {
  generate.value
  val dir = (config / sourceManaged).value / "src" / "main" / "scala"
  scala.sys.process.Process(Seq("scalafmt", "--non-interactive", "--config", ".scalafmt.conf", dir.getPath)).!(scala.sys.process.ProcessLogger(_ => ()))
  (dir ** "*.scala").get
}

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
    wartremoverExcluded += (Compile / sourceManaged).value,
    inConfig(Compile)(OpenApiGeneratorPlugin.projectSettings ++ openApiSettings("models")),
    inConfig(Test)(OpenApiGeneratorPlugin.projectSettings ++ openApiSettings("arbitraries")),
    Compile / sourceGenerators += generatedSources(Compile, Compile / openApiGenerate).taskValue,
    Test / sourceGenerators += generatedSources(Test, Test / openApiGenerate).taskValue
  )
