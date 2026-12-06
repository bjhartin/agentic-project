ThisBuild / scalaVersion := "3.3.4"
ThisBuild / organization := "com.bjhartin"
ThisBuild / version      := "0.1.0-SNAPSHOT"

ThisBuild / scalacOptions ++= Seq("-deprecation", "-feature", "-Wunused:all", "-Wvalue-discard")

lazy val root = (project in file("."))
  .settings(
    name := "agentic-project",
    libraryDependencies ++= Seq(
      "org.typelevel" %% "cats-effect"        % "3.5.7",
      "co.fs2"        %% "fs2-core"           % "3.11.0",
      "org.typelevel" %% "log4cats-slf4j"     % "2.7.0",
      "org.scalameta" %% "munit"              % "1.0.3"  % Test,
      "org.typelevel" %% "munit-cats-effect"  % "2.0.0"  % Test
    ),
    run / fork := true
  )
