# A scheduled reminder is stored as JSON that names the plugin's style class (DefaultStyleInformation, ...). If R8 renamed
# these, a reminder saved by one build could not be read back after an app update.
-keep class com.dexterous.flutterlocalnotifications.models.** { *; }
