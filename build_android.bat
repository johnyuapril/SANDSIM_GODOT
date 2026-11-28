@echo off
rem 안드로이드용 라이브러리 빌드 (Windows). 필요: Python + scons(pip install scons), Android SDK의 NDK 28.1.13356709
rem Android Studio > SDK Manager > SDK Tools > NDK (Side by side) 28.1.13356709 설치. Godot 안드로이드 내보내기 설정과 같은 SDK를 쓰면 된다.
rem godot-cpp(4.5 가지)가 이 폴더 안에 godot-cpp 로 있어야 한다: git clone -b 4.5 https://github.com/godotengine/godot-cpp
if "%ANDROID_HOME%"=="" set ANDROID_HOME=%LOCALAPPDATA%\Android\Sdk
for %%A in (arm64 x86_64) do (
  for %%T in (template_debug template_release) do (
    scons platform=android arch=%%A target=%%T -j8 || exit /b 1
  )
)
echo 끝. project\bin 에 libsandsim.android.*.so 4개가 생겼는지 확인
