#include <jni.h>

#include <array>
#include <cstring>
#include <memory>
#include <string>

#include "tinyasr.h"

namespace {

using Session = std::unique_ptr<tinyasr_session, decltype(&tinyasr_session_free)>;

struct Decoder {
    Session session{nullptr, tinyasr_session_free};
};

std::string bytes(JNIEnv* env, jbyteArray input) {
    const jsize size = env->GetArrayLength(input);
    std::string result(size, '\0');
    env->GetByteArrayRegion(input, 0, size, reinterpret_cast<jbyte*>(result.data()));
    return result;
}

// ASR returns standard UTF-8; JNI's NewStringUTF expects modified UTF-8.
jstring eventJson(JNIEnv* env, const char* json) {
    if (json == nullptr) json = "[]";
    const auto length = static_cast<jsize>(std::strlen(json));
    jbyteArray payload = env->NewByteArray(length);
    if (payload == nullptr) return nullptr;
    env->SetByteArrayRegion(payload, 0, length, reinterpret_cast<const jbyte*>(json));
    if (env->ExceptionCheck()) return nullptr;
    jclass stringClass = env->FindClass("java/lang/String");
    if (stringClass == nullptr) return nullptr;
    jmethodID fromBytes = env->GetMethodID(stringClass, "<init>", "([BLjava/lang/String;)V");
    if (fromBytes == nullptr) return nullptr;
    jstring charset = env->NewStringUTF("UTF-8");
    if (charset == nullptr) return nullptr;
    return static_cast<jstring>(env->NewObject(stringClass, fromBytes, payload, charset));
}

}  // namespace

extern "C" JNIEXPORT jlong JNICALL
Java_com_dtsretail_dtsretail_1app_TinyAsrNative_loadModels(
    JNIEnv* env, jobject, jbyteArray modelPath, jbyteArray vadPath) {
    if (tinyasr_version() != 10) return 0;
    const auto model = bytes(env, modelPath);
    if (env->ExceptionCheck()) return 0;
    const auto vad = bytes(env, vadPath);
    if (env->ExceptionCheck()) return 0;
    return reinterpret_cast<jlong>(tinyasr_load_file(model.c_str(), vad.c_str(), nullptr, 0));
}

extern "C" JNIEXPORT void JNICALL
Java_com_dtsretail_dtsretail_1app_TinyAsrNative_freeModels(JNIEnv*, jobject, jlong handle) {
    tinyasr_free(reinterpret_cast<tinyasr_models*>(handle));
}

extern "C" JNIEXPORT jlong JNICALL
Java_com_dtsretail_dtsretail_1app_TinyAsrNative_open(
    JNIEnv* env, jobject, jlong modelHandle, jbyteArray context) {
    auto* models = reinterpret_cast<tinyasr_models*>(modelHandle);
    if (!models) return 0;
    const auto phrases = bytes(env, context);
    if (env->ExceptionCheck()) return 0;

    auto decoder = std::make_unique<Decoder>();
    decoder->session.reset(tinyasr_session_new(
        models, "en", nullptr, 0, 0, nullptr, 0));
    if (!decoder->session) return 0;
    if (!phrases.empty()) {
        tinyasr_session_set_context(decoder->session.get(), nullptr, phrases.c_str(), nullptr, 0);
    }
    return reinterpret_cast<jlong>(decoder.release());
}

extern "C" JNIEXPORT jstring JNICALL
Java_com_dtsretail_dtsretail_1app_TinyAsrNative_feed(
    JNIEnv* env, jobject, jlong handle, jshortArray input, jint count) {
    auto* decoder = reinterpret_cast<Decoder*>(handle);
    std::array<jshort, 320> samples;
    if (count <= 0 || static_cast<size_t>(count) > samples.size() || count > env->GetArrayLength(input)) {
        return eventJson(env, nullptr);
    }
    env->GetShortArrayRegion(input, 0, count, samples.data());
    if (env->ExceptionCheck()) return nullptr;
    std::array<float, 320> pcm;
    for (jint index = 0; index < count; ++index) {
        pcm[index] = samples[index] / 32768.0f;
    }
    return eventJson(env, tinyasr_session_push(decoder->session.get(), pcm.data(), count));
}

extern "C" JNIEXPORT jstring JNICALL
Java_com_dtsretail_dtsretail_1app_TinyAsrNative_finish(JNIEnv* env, jobject, jlong handle) {
    auto* decoder = reinterpret_cast<Decoder*>(handle);
    return eventJson(env, tinyasr_session_finish(decoder->session.get()));
}

extern "C" JNIEXPORT void JNICALL
Java_com_dtsretail_dtsretail_1app_TinyAsrNative_close(JNIEnv*, jobject, jlong handle) {
    delete reinterpret_cast<Decoder*>(handle);
}
