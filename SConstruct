#!/usr/bin/env python
# GDExtension 빌드: scons platform=windows target=template_debug (Windows는 Visual Studio 또는 use_mingw=yes)
import os
env = SConscript("godot-cpp/SConstruct")
env.Append(CPPPATH=["src/"])
if env["platform"] == "windows" and not env.get("use_mingw"):
    env.Append(CCFLAGS=["/utf-8", "/fp:precise"])
else:
    env.Append(CCFLAGS=["-ffp-contract=off"])   # 원본 JS와 같은 결과를 내려면 곱셈-덧셈을 합치지 않음
if env["platform"] == "android":
    env.Append(LINKFLAGS=["-static-libstdc++"])   # libc++_shared.so 없이 혼자 실리게(안드로이드 고도 에디터는 딸린 .so를 못 옮기는 경우가 있음)
sources = Glob("src/core/*.cpp") + Glob("src/gdext/*.cpp")
lib = "project/bin/libsandsim{}{}".format(env["suffix"], env["SHLIBSUFFIX"])
library = env.SharedLibrary(lib, source=sources)
Default(library)
