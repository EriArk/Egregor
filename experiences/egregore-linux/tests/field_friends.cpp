// SPDX-License-Identifier: GPL-3.0-or-later
#include "../field_friends.h"
#include <cstdio>

int main(){
    FieldFriends cache;
    const QString me="12",other="13";
    auto update=[&](int serial,QJsonArray ids){
        return cache.accept(me,{{"subject",me},{"friends",ids},{"serial",serial}});
    };
    if(!update(1,{"13","14"}) || cache.current(me)!=QJsonArray{"13","14"} ||
       !cache.current(other).isEmpty())return 1;
    if(update(2,{me}) || !cache.current(me).isEmpty())return 2;
    if(update(3,{1}) || update(4,{"13","13"}) || update(5,{"13\n"}))return 3;
    QJsonArray many;
    for(int i=0;i<512;++i)many.append(QString(28, QChar('9'))+QString::number(1000+i));
    if(!update(6,many) || cache.current(me).size()!=512)return 4;
    many.append("1800");
    if(update(7,many) || !cache.current(me).isEmpty() || update(6,{"13"}))return 5;
    if(cache.accept(me,{{"subject",other},{"friends",QJsonArray{"14"}},{"serial",8}}))return 6;
    if(!update(9,{"13"}) || !update(10,{}) || !cache.current(me).isEmpty())return 7;
    if(!update(11,{"13"}))return 8;
    cache.clear();
    if(!cache.current(me).isEmpty() || update(11,{"14"}))return 9;
    std::puts("FIELD FRIENDS: limits, ownership, out-of-order replies and revocation PASS");
}
