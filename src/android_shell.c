#include "android_shell.h"

#include <jni.h>
#include <stdatomic.h>
#include <stdio.h>

#include "desktop/android_host.h"
#include "desktop/sdl_compat.h"
#include "common/launcher_files.h"
#include "quintet_menu.h"

static atomic_int s_running;

/* 1: a file was chosen, 0: none, -1: no picker (the start window then offers its own browser). */
static int PickFile(const char *title, const char *const *patterns, int num_patterns, char *out, size_t cap)
{
    (void)title; (void)patterns; (void)num_patterns;   /* the caller checks the name against the patterns */
    int result = -1;
    JNIEnv *env = (JNIEnv *)SDL_GetAndroidJNIEnv();
    jobject activity = (jobject)SDL_GetAndroidActivity();
    if (!env || !activity) return -1;
    jclass cls = (*env)->GetObjectClass(env, activity);
    jmethodID pick = (*env)->GetMethodID(env, cls, "pickFile", "()Ljava/lang/String;");
    jstring path = pick ? (jstring)(*env)->CallObjectMethod(env, activity, pick) : NULL;
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
    } else if (!path) {
        result = 0;
    } else {
        const char *s = (*env)->GetStringUTFChars(env, path, NULL);
        if (s) {
            result = snprintf(out, cap, "%s", s) < (int)cap ? 1 : 0;
            (*env)->ReleaseStringUTFChars(env, path, s);
        }
    }
    if (path) (*env)->DeleteLocalRef(env, path);
    (*env)->DeleteLocalRef(env, cls);
    (*env)->DeleteLocalRef(env, activity);
    return result;
}

void AndroidShell_Install(void)
{
    atomic_store(&s_running, 0);
    snesrecomp_android_input(0);
    launcher_set_android_open_file_picker(PickFile);
}

void AndroidShell_Frame(void) { atomic_store(&s_running, 1); }

JNIEXPORT jint JNICALL Java_recomp_host_GameActivity_nativeState(JNIEnv *env, jclass cls)
{
    (void)env; (void)cls;
    return !atomic_load(&s_running) ? 0 : Qm_WaitsForKey() ? 3 : Qm_IsOpen() ? 2 : 1;
}

JNIEXPORT void JNICALL Java_recomp_host_GameActivity_nativeButtons(JNIEnv *env, jclass cls, jint pad)
{
    (void)env; (void)cls;
    snesrecomp_android_input((uint32_t)pad);
}
