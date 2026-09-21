@echo off
rem Maven Wrapper 启动脚本（等价于官方 mvnw.cmd 的精简实现）
java -Dmaven.multiModuleProjectDirectory="%~dp0." -classpath "%~dp0.mvn\wrapper\maven-wrapper.jar" org.apache.maven.wrapper.MavenWrapperMain %*
