# TDF 1.9.0 (prebuilt APK)

`TDF.apk` is the TDF Android app (package `com.tdf.app`, version 1.9.0) supplied for testing.
The workflow does not build it: run with

```
gh workflow run agent-testers.yml -f app_dir=tdf-apk -f app_id=com.tdf.app \
  -f android_build='true' -f apk_path=TDF.apk -f android_personas=anna -f ios_personas=none -f map=robot
```
