#include "android_shell.h"

#include <android/log.h>
#include <jni.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdio.h>
#include <unistd.h>

#include "desktop/android_host.h"
#include "desktop/sdl_compat.h"
#include "common/launcher_files.h"
#include "quintet_menu.h"

static atomic_int s_running;

void AndroidShell_Viewport(int frame_w, int frame_h, int drawable_w, int drawable_h, SnesDisplayViewport *viewport)
{
    (void)frame_w; (void)frame_h;
    const int top = (int)(drawable_h * 0.05f);            /* upright: as PadLayout.java has it */
    if (drawable_w < drawable_h * 1.15f && viewport->y > top) viewport->y = top;
}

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

/* What the program says goes to Android's log ("adb logcat -s Cybernator"); otherwise nobody would ever read it. */
static void *Log(void *arg)
{
    FILE *f = fdopen((int)(intptr_t)arg, "r");
    char line[512];
    while (f && fgets(line, sizeof line, f)) __android_log_write(ANDROID_LOG_INFO, "Cybernator", line);
    return NULL;
}

static void LogToAndroid(void)
{
    int fd[2];
    pthread_t t;
    if (pipe(fd) != 0) return;
    if (pthread_create(&t, NULL, Log, (void *)(intptr_t)fd[0]) != 0) { close(fd[0]); close(fd[1]); return; }
    pthread_detach(t);
    setvbuf(stdout, NULL, _IOLBF, 0);
    setvbuf(stderr, NULL, _IOLBF, 0);
    dup2(fd[1], STDOUT_FILENO);
    dup2(fd[1], STDERR_FILENO);
    close(fd[1]);
}

void AndroidShell_Install(void)
{
    LogToAndroid();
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
