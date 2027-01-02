import Foundation

/// Local-only UI translation. English keys are a stable fallback; imported
/// packs contain text only and are bounded and validated before copying.
enum AppText {
    struct Choice { let id:String;let name:String }
    struct Pack:Codable { let name:String;let strings:[String:String] }
    enum PackError:LocalizedError { case tooLarge,badPack;var errorDescription:String? { self == .tooLarge ? "Translation file exceeds 128 KB.":"The JSON translation contains invalid or unknown UI strings." } }
    static let native:[Choice] = [
        Choice(id:"system",name:"System / 系統"),Choice(id:"en",name:"English"),
        Choice(id:"zh-Hant",name:"繁體中文"),Choice(id:"zh-Hans",name:"简体中文"),
        Choice(id:"ja",name:"日本語"),Choice(id:"fr",name:"Français"),Choice(id:"es",name:"Español")]
    private static let codes=["zh-Hant","zh-Hans","ja","fr","es"]
    private static let builtins:[String:[String:String]] = {
        var result=Dictionary(uniqueKeysWithValues:codes.map{($0,[String:String]())})
        for line in table.split(separator:"\n") {
            let columns=line.split(separator:"|",omittingEmptySubsequences:false).map(String.init)
            guard columns.count==6 else{continue}
            for (i,code) in codes.enumerated() where !columns[i+1].isEmpty { result[code]?[columns[0]]=columns[i+1] }
        }
        return result
    }()
    private static var custom:[String:Pack]=load()
    private(set) static var active="en"
    static var choices:[Choice] { native+custom.keys.sorted().compactMap { id in custom[id].map{Choice(id:id,name:$0.name)} } }
    static func preferred(_ languages:[String])->String {
        for name in languages {
            let x=name.lowercased().replacingOccurrences(of:"_",with:"-")
            if x=="zh" || x.hasPrefix("zh-") {
                return x.contains("hant") || (!x.contains("hans") && ["-tw","-hk","-mo"].contains(where:{x.hasSuffix($0)})) ? "zh-Hant":"zh-Hans"
            }
            if let p=x.split(separator:"-").first,["en","ja","fr","es"].contains(String(p)) { return String(p) }
        }
        return "en"
    }
    static func use(_ choice:String) { active=choice=="system" ? preferred(Locale.preferredLanguages):(native.contains{$0.id==choice} || custom[choice] != nil ? choice:"en") }
    static func text(_ english:String)->String { custom[active]?.strings[english] ?? builtins[active]?[english] ?? english }
    static var keys:Set<String> { Set(builtins.values.flatMap{$0.keys}) }
    private static var folder:URL { Store.folder.appendingPathComponent("Languages",isDirectory:true) }
    private static func valid(_ v:String,limit:Int)->Bool {
        !v.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && v.count<=limit &&
        !v.unicodeScalars.contains{CharacterSet.controlCharacters.contains($0) && $0.value != 10} &&
        !v.unicodeScalars.contains{(0x202A...0x202E).contains($0.value) || (0x2066...0x2069).contains($0.value)}
    }
    static func decode(_ data:Data)throws->Pack {
        guard data.count<=131072 else{throw PackError.tooLarge}
        guard let p=try? JSONDecoder().decode(Pack.self,from:data),valid(p.name,limit:40),!p.name.contains("\n"),!p.strings.isEmpty,p.strings.count<=keys.count else{throw PackError.badPack}
        guard p.strings.allSatisfy({ keys.contains($0.key) && valid($0.value,limit:400) }) else{throw PackError.badPack}
        return p
    }
    private static func load()->[String:Pack] {
        var result:[String:Pack]=[:]
        let files=(try? FileManager.default.contentsOfDirectory(at:folder,includingPropertiesForKeys:[.isRegularFileKey,.fileSizeKey])) ?? []
        for u in files.sorted(by:{$0.lastPathComponent<$1.lastPathComponent}).prefix(24) where u.pathExtension=="json" {
            guard let info=try? u.resourceValues(forKeys:[.isRegularFileKey,.fileSizeKey]),info.isRegularFile==true,(info.fileSize ?? Int.max)<=131072,let d=try? Data(contentsOf:u),let p=try? decode(d) else{continue}
            result[u.deletingPathExtension().lastPathComponent]=p
        }
        return result
    }
    static func importPack(_ u:URL)throws->String {
        let info=try u.resourceValues(forKeys:[.fileSizeKey,.isRegularFileKey]);guard info.isRegularFile==true, (info.fileSize ?? Int.max)<=131072 else{throw PackError.tooLarge}
        let data=try Data(contentsOf:u),p=try decode(data)
        let id="local-"+UUID().uuidString;guard custom.count<24 else{throw PackError.badPack}
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        try data.write(to:folder.appendingPathComponent(id+".json"),options:.atomic)
        custom[id]=p;return id
    }
    static func removePack(_ id:String)throws {
        guard custom[id] != nil,id.hasPrefix("local-") else { throw PackError.badPack }
        try FileManager.default.trashItem(at:folder.appendingPathComponent(id+".json"),resultingItemURL:nil)
        custom.removeValue(forKey:id)
    }
    static func template()throws->Data {
        let enc=JSONEncoder();enc.outputFormatting=[.prettyPrinted,.sortedKeys]
        return try enc.encode(Pack(name:"My language",strings:Dictionary(uniqueKeysWithValues:keys.map{($0,$0)})))
    }
    // Independent compact translations of actual controls; don't localize user names.
    private static let table = """
Language|語言|语言|言語|Langue|Idioma
Export language template…|匯出語言範本…|导出语言模板…|翻訳テンプレートを出力…|Exporter le modèle…|Exportar plantilla…
Import translation…|匯入翻譯…|导入翻译…|翻訳を読み込む…|Importer une traduction…|Importar traducción…
Remove imported language…|移除自訂語言…|移除自定义语言…|追加した言語を削除…|Retirer la langue importée…|Quitar idioma importado…
Click: taps with a paw|點擊：伸出前足|点击：伸出前足|クリック：前脚でタップ|Clic : tape d’une patte|Clic: toca con una pata
Drag: pulls with both paws|拖曳：雙足拉動|拖动：双足拉动|ドラッグ：両脚で引く|Glisser : tire avec les deux pattes|Arrastrar: tira con las dos patas
Scroll: rolls up|捲動：翻滾|滚动：翻滚|スクロール：転がる|Défilement : roule|Desplazar: rueda
Volume keys: talks|音量鍵：說話|音量键：说话|音量キー：話す|Volume : parle|Volumen: habla
Gentle shake: purrs|輕搖：撒嬌|轻摇：撒娇|軽い振り：ごろごろ|Secousse douce : ronronne|Sacudida suave: ronronea
Hard shake: gets dizzy|猛搖：暈眩|猛摇：晕眩|強い振り：目を回す|Secousse forte : étourdi|Sacudida fuerte: se marea
An app opening: waits with you|開啟應用：陪伴等待|打开应用：陪伴等待|アプリ起動：一緒に待つ|Ouverture : attend avec vous|Abrir app: espera contigo
Left alone: sits, then sleeps|閒置：坐下，然後睡覺|闲置：坐下，然后睡觉|待機：座って眠る|Au repos : s’assied puis dort|En reposo: se sienta y duerme
Choose a local translation JSON file.|選擇本機 JSON 翻譯檔案。|选择本地 JSON 翻译文件。|ローカルの翻訳JSONを選択。|Choisissez un fichier JSON local.|Elige un JSON local de traducción.
Golden|暖金|暖金|ゴールド|Doré|Dorado
Rose yarn|玫瑰線團|玫瑰线团|ローズ|Rose|Rosa
Ocean mist|海霧藍|海雾蓝|青い霧|Brume bleue|Bruma azul
On|開啟|开启|オン|Activé|Activado
Off|關閉|关闭|オフ|Désactivé|Desactivado
Turn On|開啟|开启|オンにする|Activer|Activar
Turn Off|關閉|关闭|オフにする|Désactiver|Desactivar
Style|造型|造型|スタイル|Style|Estilo
Styles|造型|造型|スタイル一覧|Styles|Estilos
Cursor|游標|光标|カーソル|Curseur|Cursor
Customize…|自訂…|自定义…|カスタマイズ…|Personnaliser…|Personalizar…
Quit Cat Cursor|結束 Cat Cursor|退出 Cat Cursor|Cat Cursorを終了|Quitter Cat Cursor|Salir de Cat Cursor
Sound Effects|音效|音效|効果音|Effets sonores|Efectos de sonido
Put the Yarn Away|收起線團|收起线团|毛糸玉をしまう|Ranger la pelote|Guardar el ovillo
Throw a Ball of Yarn|丟個線團|扔个线团|毛糸玉を投げる|Lancer une pelote|Lanzar un ovillo
Clear Spider Web|清除蛛網|清除蛛网|クモの巣を消す|Effacer la toile|Borrar la telaraña
Move Spider to This Display|移至此螢幕|移动到此屏幕|この画面に移す|Déplacer sur cet écran|Mover a esta pantalla
Drag to turn|拖曳旋轉|拖动旋转|ドラッグして回転|Glisser pour tourner|Arrastra para girar
Show bones|顯示骨架|显示骨架|骨格を表示|Afficher le squelette|Mostrar esqueleto
Surprise me|隨機造型|随机造型|おまかせ|Surprends-moi|Sorpréndeme
Copy this style|複製造型|复制造型|スタイルを複製|Dupliquer le style|Duplicar estilo
Delete|刪除|删除|削除|Supprimer|Eliminar
Name|名稱|名称|名前|Nom|Nombre
Character|角色|角色|キャラクター|Personnage|Personaje
Change anything to start your own copy.|編輯即可建立自己的造型。|编辑即可创建自己的造型。|編集すると自分のコピーを作成します。|Modifiez pour créer une copie.|Edita para crear tu copia.
Main colour|主要顏色|主要颜色|メインカラー|Couleur principale|Color principal
Details|細節|细节|細部|Détails|Detalles
Second colour|次要顏色|次要颜色|サブカラー|Couleur secondaire|Color secundario
Highlights|高光|高光|ハイライト|Reflets|Reflejos
Power|超能力|超能力|能力|Pouvoir|Poder
Use my own picture…|使用自己的照片…|使用自己的照片…|自分の画像を使う…|Utiliser mon image…|Usar mi imagen…
Emoji|表情符號|表情符号|絵文字|Emoji|Emoji
Emoji list|表情符號列表|表情符号列表|絵文字一覧|Liste des emojis|Lista de emojis
Arachnid|蜘蛛造型|蜘蛛造型|クモの外見|Apparence de l’araignée|Aspecto de la araña
Pattern|花紋|花纹|模様|Motif|Patrón
Solid|純色|纯色|単色|Uni|Liso
Dorsal markings|背部花紋|背部花纹|背中の模様|Motifs dorsaux|Marcas dorsales
Body colour|身體顏色|身体颜色|体の色|Couleur du corps|Color del cuerpo
Legs and markings|腿與花紋|腿与花纹|脚と模様|Pattes et motifs|Patas y marcas
Eyes|眼睛|眼睛|目|Yeux|Ojos
Pupils|瞳孔|瞳孔|瞳孔|Pupilles|Pupilas
Eye size|眼睛大小|眼睛大小|目の大きさ|Taille des yeux|Tamaño de ojos
Pupil size|瞳孔大小|瞳孔大小|瞳孔の大きさ|Taille des pupilles|Tamaño de pupilas
Abdomen|腹部|腹部|腹部|Abdomen|Abdomen
Thorax|胸部|胸部|胸部|Thorax|Tórax
Leg span|腿幅|腿幅|脚の幅|Envergure des pattes|Amplitud de patas
Weave after 50 seconds idle|閒置 50 秒後織網|闲置 50 秒后织网|50秒後に巣作り|Tisser après 50 s d’inactivité|Tejer tras 50 s de inactividad
Coat|毛色|毛色|毛並み|Pelage|Pelaje
Inside of ears|耳內顏色|耳内颜色|耳の内側|Intérieur des oreilles|Interior de orejas
Face|臉部|脸部|顔|Visage|Cara
Nose|鼻子|鼻子|鼻|Nez|Nariz
Shape|體型|体型|体型|Forme|Forma
Body|身體|身体|体|Corps|Cuerpo
Head|頭部|头部|頭|Tête|Cabeza
Ears|耳朵|耳朵|耳|Oreilles|Orejas
Tail|尾巴|尾巴|しっぽ|Queue|Cola
Tail fluff|尾巴蓬鬆度|尾巴蓬松度|しっぽのふくらみ|Volume de la queue|Volumen de cola
Extras|配件|配件|アクセサリー|Accessoires|Accesorios
Wearing|佩戴|佩戴|装着|Porter|Llevar
Its colour|配件顏色|配件颜色|アクセサリーの色|Sa couleur|Su color
Sticker|描邊|描边|縁取り|Contour|Contorno
Edge colour|描邊顏色|描边颜色|縁の色|Couleur du contour|Color del borde
Edge width|描邊寬度|描边宽度|縁の幅|Épaisseur du contour|Grosor del borde
Says|說話文字|说话文字|セリフ|Dit|Dice
Hearts and stars|愛心與星星|爱心与星星|ハートと星|Cœurs et étoiles|Corazones y estrellas
Power colour|能力顏色|能力颜色|能力の色|Couleur du pouvoir|Color del poder
Clear web|清除蛛網|清除蛛网|巣を消す|Effacer la toile|Borrar la telaraña
Move to this display|移至此螢幕|移至此屏幕|この画面へ|Sur cet écran|A esta pantalla
Click to return; a manual weave gets a 15-second viewing window.|點擊返回；手動織網可觀賞 15 秒。|点击返回；手动织网可观看 15 秒。|クリックで戻る。手動の巣作りは15秒鑑賞できます。|Cliquez pour revenir. Le tissage manuel dure 15 s.|Haz clic para volver. El tejido manual se ve 15 s.
The spider weaves in the screen corner. Your normal pointer stays visible; all clicks pass through.|蜘蛛在角落織網，原游標可見，點擊不受阻擋。|蜘蛛在角落织网，原光标可见，点击不受阻挡。|画面の隅で巣作り。通常のポインタとクリックはそのまま。|L’araignée tisse dans le coin sans bloquer le pointeur ni les clics.|La araña teje en la esquina sin bloquear el puntero ni los clics.
Respect system Reduce Motion|遵循系統減少動態效果|遵循系统减少动态效果|視差効果を減らす設定に従う|Respecter Réduire les animations|Respetar Reducir movimiento
Adapt animation to Low Power Mode|低電量模式降低動畫負載|低电量模式降低动画负载|低電力モードに合わせる|Adapter au mode économie d’énergie|Adaptar al modo de bajo consumo
Size|大小|大小|大きさ|Taille|Tamaño
Opacity|不透明度|不透明度|不透明度|Opacité|Opacidad
Hide the normal arrow|隱藏原游標|隐藏原光标|通常の矢印を隠す|Masquer le pointeur normal|Ocultar la flecha normal
Show a dot where you click|顯示點擊位置的小點|显示点击位置的小点|クリック位置を示す|Afficher le point de clic|Mostrar el punto de clic
Step aside while I type|輸入文字時讓開|输入文字时让开|入力中は隠れる|S’effacer pendant la frappe|Apartarse al escribir
Nap when I'm away|離開時打盹|离开时打盹|離席中は昼寝|Faire la sieste en mon absence|Dormitar en mi ausencia
Sound effects|音效|音效|効果音|Effets sonores|Efectos de sonido
Volume|音量|音量|音量|Volume|Volumen
Open when I log in|登入時開啟|登录时启动|ログイン時に起動|Ouvrir à la connexion|Abrir al iniciar sesión
What it reacts to|互動方式|互动方式|反応一覧|Réactions|Reacciones
Control-Option-Command-C turns the cat on or off from anywhere.|Control-Option-Command-C 可隨時開關寵物。|Control-Option-Command-C 可随时开关宠物。|Control-Option-Command-C で切り替え。|Control-Option-Command-C active ou désactive le compagnon.|Control-Option-Command-C activa o desactiva la mascota.
Idle play|閒置玩耍|闲置玩耍|待機中の遊び|Jeu au repos|Juego en reposo
No toy|不玩玩具|不玩玩具|おもちゃなし|Aucun jouet|Sin juguete
Surprise toy|隨機玩具|随机玩具|ランダム|Jouet surprise|Juguete sorpresa
Yarn ball|線團|线团|毛糸玉|Pelote|Ovillo
Wind-up mouse|發條鼠|发条鼠|ぜんまいネズミ|Souris mécanique|Ratón de cuerda
Feather|羽毛|羽毛|羽根|Plume|Pluma
Plush fish|魚形布偶|鱼形布偶|ぬいぐるみの魚|Poisson en peluche|Pez de peluche
Preview toy|預覽玩具|预览玩具|遊びをプレビュー|Aperçu du jouet|Vista previa del juguete
Optional toys play only after quiet idle; input stops them.|安靜閒置才玩耍，一有操作立即停止。|安静闲置才玩耍，一有操作立即停止。|静かな待機時のみ遊び、入力で停止。|Le jeu commence au repos et cesse dès une interaction.|Juega solo en reposo y se detiene con cualquier interacción.
Import a transparent PNG from your device. No upload or account required.|匯入本機透明 PNG，無需上傳或帳號。|导入本地透明 PNG，无需上传或账号。|透過PNGをローカルから読み込み。アップロード不要。|Importer un PNG transparent local, sans compte ni envoi.|Importa un PNG transparente local, sin subirlo ni crear una cuenta.
Idle|待機|待机|待機|Repos|Reposo
Walk|走路|走路|歩く|Marcher|Caminar
Run|奔跑|奔跑|走る|Courir|Correr
Sit|坐下|坐下|座る|S’asseoir|Sentarse
Loading|等待|等待|待つ|Attendre|Esperar
Sleep|睡覺|睡觉|眠る|Dormir|Dormir
Wake up|醒來|醒来|起きる|Se réveiller|Despertar
Left paw|左前足|左前足|左前脚|Patte gauche|Pata izquierda
Right paw|右前足|右前足|右前脚|Patte droite|Pata derecha
Both paws|雙前足|双前足|両前脚|Deux pattes|Ambas patas
Drag|拖曳|拖动|引っ張る|Tirer|Arrastrar
Spin and fall|旋轉跌倒|旋转跌倒|回って転ぶ|Tourner et tomber|Girar y caer
Purr and turn|撒嬌轉身|撒娇转身|ごろごろ回る|Ronronner|Ronronear
Stretch|伸懶腰|伸懒腰|伸び|S’étirer|Estirarse
Talk|說話|说话|話す|Parler|Hablar
Roll|翻滾|翻滚|転がる|Rouler|Rodar
Cat|貓|猫|猫|Chat|Gato
Fox|狐狸|狐狸|キツネ|Renard|Zorro
Bunny|兔子|兔子|ウサギ|Lapin|Conejo
Bear|熊|熊|クマ|Ours|Oso
Dog|狗|狗|犬|Chien|Perro
Spider|蜘蛛|蜘蛛|クモ|Araignée|Araña
Picture / emoji|圖片／表情|图片／表情|画像／絵文字|Image / emoji|Imagen / emoji
Tabby stripes|虎斑|虎斑|縞模様|Rayures|Rayas
Tuxedo|燕尾服|燕尾服|タキシード|Smoking|Esmoquin
Patches|色斑|色斑|ぶち|Taches|Manchas
Dark points|深色重點|深色重点|ポイント|Extrémités foncées|Puntas oscuras
Spots|斑點|斑点|斑点|Pois|Lunares
Hero suit and mask|英雄服與面具|英雄服与面具|スーツとマスク|Costume et masque|Traje y máscara
Hero suit and hood|英雄服與兜帽|英雄服与兜帽|スーツとフード|Costume et capuche|Traje y capucha
None|無|无|なし|Aucun|Ninguno
Collar and bell|項圈鈴鐺|项圈铃铛|首輪と鈴|Collier et clochette|Collar y campana
Bow|蝴蝶結|蝴蝶结|リボン|Nœud|Lazo
Santa hat|聖誕帽|圣诞帽|サンタ帽|Bonnet de Noël|Gorro de Navidad
Cape|披風|披风|マント|Cape|Capa
Lightning|閃電|闪电|稲妻|Foudre|Rayo
Fire|火焰|火焰|炎|Feu|Fuego
Ice|冰霜|冰霜|氷|Glace|Hielo
Earthquake|地震|地震|地震|Séisme|Terremoto
Shadow|暗影|暗影|影|Ombre|Sombra
Stardust|星塵|星尘|星屑|Poussière d’étoiles|Polvo estelar
What's new|新版本內容|新版本内容|新機能|Nouveautés|Novedades
Check for Updates…|檢查更新⋯|检查更新…|アップデートを確認…|Rechercher les mises à jour…|Buscar actualizaciones…
Release notes|版本說明|版本说明|リリースノート|Notes de version|Notas de la versión
Done|完成|完成|完了|Terminé|Listo
Spider has its own menu entry and faster, denser webs.|蜘蛛有獨立的選單入口，織網更快、更密。|蜘蛛有独立菜单入口，织网更快、更密。|クモ専用メニューと、より速く密な巣作り。|Menu dédié à l’araignée et toiles plus rapides et denses.|Menú propio de la araña y redes más rápidas y densas.
Four optional idle toys, with play paused during input.|四款選用的閒置玩具，操作時立即停止玩耍。|四款可选闲置玩具，操作时立即停止玩耍。|4 種の任意のおもちゃ。入力中は遊びを停止。|Quatre jouets facultatifs, en pause pendant la saisie.|Cuatro juguetes opcionales; el juego se pausa al interactuar.
Six languages, local custom translations and three themes.|六種語言、本機自訂翻譯及三種主題。|六种语言、本地自定义翻译和三种主题。|6 言語、ローカルの翻訳、3 種のテーマ。|Six langues, traductions locales et trois thèmes.|Seis idiomas, traducciones locales y tres temas.
See the release notes for changes in this version.|請參閱此版本的更新說明。|请参阅此版本的更新说明。|このバージョンの変更はリリースノートをご覧ください。|Consultez les notes de version pour les changements.|Consulta las notas de la versión para conocer los cambios.
See release notes for signing and security status. This notice does not download or install software.|簽名和安全狀態請參閱版本說明。此提示不會下載或安裝軟件。|签名和安全状态请参阅版本说明。此提示不会下载或安装软件。|署名とセキュリティの状態はリリースノートを参照してください。この通知はソフトウェアを取得・インストールしません。|Consultez les notes pour la signature et la sécurité. Cet avis ne télécharge ni n’installe de logiciel.|Consulta las notas para ver la firma y la seguridad. Este aviso no descarga ni instala software.
"""
}
func L(_ key:String)->String { AppText.text(key) }
