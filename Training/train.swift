import Foundation
import CreateML
let examples=[
"rest":"今天好累|太累了想休息|没力气|累到不想动|只想坐一会|好困啊|休息一下|不做运动|工作压力好大|有点难过|今天不想运动|别催我|只想安静坐坐|好烦|想躺平|很疲惫|陪我聊聊|好想睡觉|不想动|心情不好",
"walk":"想出去散步|想走走|去户外|去海边|出去透气|下楼溜达|走一小段路|天气很好去公园吧|想出门|外面天气不错|晒太阳|操场走一圈|去外面转转|想吹风|陪我出去走走|散散步|去学校外边逛逛|出发|我想散步|到外面去",
"indoor":"在宿舍想动一动|不想出门|在家做运动|外面下雨|室内运动|原地踏步|不方便出去|不出门|就在这里|宿舍里活动一下|雨天|不想出去走|来点运动|没有空间|房间里|外面太冷了|我在寝室|在屋里|陪我踏步|在室内",
"stretch":"肩膀很僵|舒展抬臂|一直坐着|久坐|刚下课想伸懒腰|坐了一天|想伸展|想舒展一下|时间很短|只有一分钟|课间活动|快上课了|只有半分钟|马上开会|放松一下胳膊|活动上肢|抬手|伸伸胳膊|拉伸|想活动一下肩膀",
"eyes":"眼睛好累|想看远方|一直盯着屏幕|刚看完书|看海|看风景|看看天空|远眺|窗外|护眼|看电脑很久|眼睛想休息|用了很久手机|看了一天电脑|想看看远处|看窗外|屏幕看久了|眼睛疲劳|盯屏幕太久|看看海面"]
let rows=examples.flatMap{ k,v in v.split(separator:"|").map{(String($0),k)} }
let data=try MLDataTable(dictionary:["text":rows.map{$0.0},"intent":rows.map{$0.1}])
let classifier=try MLTextClassifier(trainingData:data,textColumn:"text",labelColumn:"intent",parameters:.init(validation:.none,algorithm:.maxEnt(revision:1)))
try classifier.write(to:URL(fileURLWithPath:"../BayIntent.mlmodel"))
