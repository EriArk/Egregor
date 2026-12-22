// SPDX-License-Identifier: GPL-3.0-or-later
// Test parent for local_speech.py. Never shipped in a game. No account or
// network code. Only a disposable, minimal Godot project is started.
#include "../local_speech.h"
#include <sys/wait.h>

int main(int argc,char** argv) {
    if(argc!=2)return 2;
    if(QByteArrayView(argv[1])=="--local-speech-v1") {
        const auto mode=qgetenv("LOCAL_SPEECH_TEST");
        if(mode=="crash")return 3;
        if(mode=="malformed")Egregore::LocalSpeech::writeFrame(0,"corrupt");
        if(mode=="missing")Egregore::LocalSpeech::writeFrame(0,R"({"abi":1,"voices":[]})");
        if(mode=="timeout" || mode=="malformed" || mode=="missing") {
            // The adapter must reap even a nonresponsive worker.
            ::sleep(12);
            return 4;
        }
        return Egregore::LocalSpeech::run();
    }
    if(!QFileInfo::exists("game/test.gd"))return 5;
    if(QByteArrayView(argv[1])!="legacy")
        qputenv("EGREGORE_SPEECH_V1",QByteArray::number(::getpid()));
    qputenv("LOCAL_SPEECH_TEST",argv[1]);
    const auto pid=::fork();
    if(pid<0)return 6;
    if(!pid) {
        ::prctl(PR_SET_PDEATHSIG,SIGKILL);
        ::execl("./godot","godot","--headless","--path","game","--script","res://test.gd","--",
                argv[1],static_cast<char*>(nullptr));
        ::_exit(7);
    }
    int status=0;
    if(::waitpid(pid,&status,0)!=pid || !WIFEXITED(status))return 8;
    return WEXITSTATUS(status);
}
