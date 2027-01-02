# Mishraa Release R8 / ProGuard Keep Rules
# Keep Flutter engine, plugins, MethodChannels & app bridges
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class com.mishraa.app.** { *; }

# Keep MediaSessionCompat / NotificationCompat media controls
-keep class androidx.media.** { *; }
-keep class android.support.v4.media.** { *; }

# Keep NewPipeExtractor and Mozilla Rhino JS engine (uses runtime reflection)
-keep class org.schabi.newpipe.** { *; }
-keep class org.mozilla.javascript.** { *; }
-keep class org.mozilla.classfile.** { *; }
-keep class org.jsoup.** { *; }
-keep class com.grack.nanojson.** { *; }
-keep class com.google.protobuf.** { *; }
-keep class org.nibor.autolink.** { *; }

# Keep OkHttp / Okio & Google Sign-In / Credentials / ExoPlayer runtime reflection
-keep class okhttp3.** { *; }
-keep class okio.** { *; }
-dontwarn okhttp3.**
-dontwarn okio.**
-dontwarn org.mozilla.**
-dontwarn org.schabi.newpipe.**
-dontwarn org.jsoup.**
-dontwarn com.google.code.findbugs.**
-dontwarn edu.umd.cs.findbugs.**
-dontwarn javax.annotation.**
-dontwarn javax.imageio.**
-dontwarn java.awt.**
-dontwarn java.beans.**
-dontwarn org.conscrypt.**
-dontwarn org.bouncycastle.**
-dontwarn org.openjsse.**
-dontwarn org.slf4j.**
-dontwarn sun.misc.**
# Optional Google Play Core classes referenced by Flutter's deferred components loader
-dontwarn com.google.android.play.core.splitcompat.**
-dontwarn com.google.android.play.core.splitinstall.**
-dontwarn com.google.android.play.core.tasks.**

# Keep attributes needed for reflection, annotations, and Kotlin metadata
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod,Exceptions
-keep class kotlin.Metadata { *; }

# Keep Firebase / just_audio / google_sign_in generated classes
-keep class com.ryanheise.** { *; }
-keep class io.flutter.plugins.googlesignin.** { *; }
-keep class androidx.credentials.** { *; }
-keep class com.google.android.libraries.identity.googleid.** { *; }
-keep class com.google.android.exoplayer2.** { *; }
-keep class androidx.media3.** { *; }
