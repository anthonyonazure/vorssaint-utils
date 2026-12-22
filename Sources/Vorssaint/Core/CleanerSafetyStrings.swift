// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// Text for the Cleaner's safety checks: files another app has open, folders
/// that could not be read, iCloud copies, space shared between copies, the
/// uninstaller's in-use and footprint labels, and the read-only login items.
struct CleanerSafetyStrings {
    let inUseFormat: String
    let inUseSomeApp: String
    let skippedInUseFormat: String
    let skippedProtected: String
    let fullDiskAccessNote: String
    let unreadableFoldersFormat: String
    let cloudCopy: String
    let sharedSpace: String
    let freesUpToFormat: String
    let upToFormat: String
    let removedUpToFormat: String
    let lastUsedUnknown: String
    let runningNow: String
    let opensAtLogin: String
    let footprintFormat: String
    let footprintPartial: String
    let startupBackgroundSection: String
    let startupDaemonSection: String
    let startupOpenSettings: String
    let startupHelperFormat: String
    let startupAgentFormat: String
    let startupDaemonFormat: String
    let startupDaemonSource: String
    let startupOn: String
    let startupOff: String
    let startupUnreadable: String
}

extension FeatureStrings {
    static func cleanerSafety(_ language: AppLanguage) -> CleanerSafetyStrings {
        switch language {
        case .enUS, .cs, .ca: return .enUS
        case .nl: return .nl
        case .ptBR: return .ptBR
        case .tr: return .tr
        case .ru: return .ru
        case .es: return .es
        case .sk: return .sk
        case .de: return .de
        case .fr: return .fr
        case .it: return .it
        case .ja: return .ja
        case .ko: return .ko
        case .zhHans: return .zhHans
        case .zhTW: return .zhTW
        case .zhHK: return .zhHK
        case .uk: return .uk
        }
    }
}

extension CleanerSafetyStrings {
    static let nl = CleanerSafetyStrings(
        inUseFormat: "In gebruik door %@",
        inUseSomeApp: "een andere app",
        skippedInUseFormat: "Niet verwijderd: nog geopend in %@. Sluit de app af en probeer het opnieuw.",
        skippedProtected: "Niet verwijderd: hoort bij een codeopslagplaats, database of fotocatalogus",
        fullDiskAccessNote: "Zonder volledige schijftoegang kunnen sommige mappen niet worden gelezen. Er kunnen dus bestanden ontbreken in deze lijst.",
        unreadableFoldersFormat: "Mappen overgeslagen omdat ze niet konden worden gelezen: %d. Deze lijst kan onvolledig zijn.",
        cloudCopy: "In iCloud: verplaatsen naar de prullenmand verwijdert dit ook van je andere apparaten",
        sharedSpace: "Deelt schijfruimte met een ander bestand, dus verwijderen maakt weinig of geen ruimte vrij",
        freesUpToFormat: "Maakt tot %@ vrij",
        upToFormat: "Tot %@",
        removedUpToFormat: "Tot %@ verwijderd",
        lastUsedUnknown: "Laatst gebruikt: onbekend",
        runningNow: "Nu actief",
        opensAtLogin: "Opent bij inloggen",
        footprintFormat: "App %1$@ + gegevens %2$@",
        footprintPartial: "Zonder volledige schijftoegang worden sommige appgegevens niet meegeteld",
        startupBackgroundSection: "Inlogonderdelen en achtergrondonderdelen (alleen bekijken)",
        startupDaemonSection: "Systeemdiensten (alleen bekijken)",
        startupOpenSettings: "Instellingen voor inlogonderdelen…",
        startupHelperFormat: "Inloghulpprogramma van %@",
        startupAgentFormat: "Achtergrondagent van %@",
        startupDaemonFormat: "Systeemdienst van %@",
        startupDaemonSource: "Uit /Library/LaunchDaemons. Wijzigen vereist een beheerder.",
        startupOn: "Aan",
        startupOff: "Uit",
        startupUnreadable: "De lijst met inlogonderdelen kon niet worden gelezen. Open de instellingen voor inlogonderdelen om deze te bekijken."
    )

    static let enUS = CleanerSafetyStrings(
        inUseFormat: "In use by %@",
        inUseSomeApp: "another app",
        skippedInUseFormat: "Not removed: still open in %@. Quit it and try again.",
        skippedProtected: "Not removed: it belongs to a code repository, a database or a photo catalog",
        fullDiskAccessNote: "Without Full Disk Access some folders can’t be read, so this list may be missing files.",
        unreadableFoldersFormat: "Folders skipped because they couldn’t be read: %d. This list may be incomplete.",
        cloudCopy: "In iCloud: moving it to the Trash also removes it from your other devices",
        sharedSpace: "Shares its space with another file, so removing it frees little or nothing",
        freesUpToFormat: "Frees up to %@",
        upToFormat: "Up to %@",
        removedUpToFormat: "Up to %@ removed",
        lastUsedUnknown: "Last used: unknown",
        runningNow: "Running now",
        opensAtLogin: "Opens at login",
        footprintFormat: "App %1$@ + data %2$@",
        footprintPartial: "Some app data isn’t counted without Full Disk Access",
        startupBackgroundSection: "Login items and background items (view only)",
        startupDaemonSection: "System-wide services (view only)",
        startupOpenSettings: "Login Items Settings…",
        startupHelperFormat: "Login helper of %@",
        startupAgentFormat: "Background agent of %@",
        startupDaemonFormat: "System-wide service of %@",
        startupDaemonSource: "From /Library/LaunchDaemons. Changing it needs an administrator.",
        startupOn: "On",
        startupOff: "Off",
        startupUnreadable: "The list of login items couldn’t be read. Open Login Items Settings to see it."
    )

    static let ptBR = CleanerSafetyStrings(
        inUseFormat: "Em uso por %@",
        inUseSomeApp: "outro app",
        skippedInUseFormat: "Não removido: ainda aberto em %@. Encerre o app e tente de novo.",
        skippedProtected: "Não removido: faz parte de um repositório de código, de um banco de dados ou de um catálogo de fotos",
        fullDiskAccessNote: "Sem Acesso Total ao Disco algumas pastas não podem ser lidas, então podem faltar arquivos nesta lista.",
        unreadableFoldersFormat: "Pastas ignoradas por não poderem ser lidas: %d. Esta lista pode estar incompleta.",
        cloudCopy: "No iCloud: movê-lo para o Lixo também o remove dos seus outros dispositivos",
        sharedSpace: "Compartilha espaço com outro arquivo, então removê-lo libera pouco ou nada",
        freesUpToFormat: "Libera até %@",
        upToFormat: "Até %@",
        removedUpToFormat: "Até %@ removidos",
        lastUsedUnknown: "Último uso: desconhecido",
        runningNow: "Em execução agora",
        opensAtLogin: "Abre ao iniciar sessão",
        footprintFormat: "App %1$@ + dados %2$@",
        footprintPartial: "Parte dos dados do app não é contada sem Acesso Total ao Disco",
        startupBackgroundSection: "Itens de início e itens em segundo plano (somente leitura)",
        startupDaemonSection: "Serviços de todo o sistema (somente leitura)",
        startupOpenSettings: "Ajustes de Itens de Início…",
        startupHelperFormat: "Auxiliar de início de %@",
        startupAgentFormat: "Agente em segundo plano de %@",
        startupDaemonFormat: "Serviço de sistema de %@",
        startupDaemonSource: "De /Library/LaunchDaemons. Alterá-lo exige um administrador.",
        startupOn: "Ativado",
        startupOff: "Desativado",
        startupUnreadable: "Não foi possível ler a lista de itens de início. Abra os Ajustes de Itens de Início para vê-la."
    )

    static let tr = CleanerSafetyStrings(
        inUseFormat: "%@ tarafından kullanılıyor",
        inUseSomeApp: "başka bir uygulama",
        skippedInUseFormat: "Kaldırılmadı: hâlâ %@ içinde açık. Uygulamadan çıkıp yeniden deneyin.",
        skippedProtected: "Kaldırılmadı: bir kod deposuna, bir veritabanına veya bir fotoğraf kataloğuna ait",
        fullDiskAccessNote: "Tam Disk Erişimi olmadan bazı klasörler okunamaz, bu yüzden bu listede eksik dosyalar olabilir.",
        unreadableFoldersFormat: "Okunamadığı için atlanan klasörler: %d. Bu liste eksik olabilir.",
        cloudCopy: "iCloud’da: Çöp Sepeti’ne taşımak onu diğer aygıtlarınızdan da kaldırır",
        sharedSpace: "Alanını başka bir dosyayla paylaşıyor, bu yüzden kaldırmak çok az yer açar veya hiç açmaz",
        freesUpToFormat: "En fazla %@ boşaltır",
        upToFormat: "En fazla %@",
        removedUpToFormat: "En fazla %@ kaldırıldı",
        lastUsedUnknown: "Son kullanım: bilinmiyor",
        runningNow: "Şu anda çalışıyor",
        opensAtLogin: "Oturum açılırken açılır",
        footprintFormat: "Uygulama %1$@ + veri %2$@",
        footprintPartial: "Tam Disk Erişimi olmadan uygulama verilerinin bir kısmı sayılmaz",
        startupBackgroundSection: "Giriş öğeleri ve arka plan öğeleri (yalnızca görüntüleme)",
        startupDaemonSection: "Sistem genelindeki hizmetler (yalnızca görüntüleme)",
        startupOpenSettings: "Giriş Öğeleri Ayarları…",
        startupHelperFormat: "%@ giriş yardımcısı",
        startupAgentFormat: "%@ arka plan aracısı",
        startupDaemonFormat: "%@ sistem hizmeti",
        startupDaemonSource: "/Library/LaunchDaemons konumundan. Değiştirmek için yönetici gerekir.",
        startupOn: "Açık",
        startupOff: "Kapalı",
        startupUnreadable: "Giriş öğeleri listesi okunamadı. Görmek için Giriş Öğeleri Ayarları’nı açın."
    )

    static let ru = CleanerSafetyStrings(
        inUseFormat: "Используется: %@",
        inUseSomeApp: "другое приложение",
        skippedInUseFormat: "Не удалено: файл всё ещё открыт в %@. Закройте приложение и повторите.",
        skippedProtected: "Не удалено: файл относится к репозиторию кода, базе данных или каталогу фотографий",
        fullDiskAccessNote: "Без полного доступа к диску некоторые папки нельзя прочитать, поэтому в списке могут быть не все файлы.",
        unreadableFoldersFormat: "Пропущено папок, которые не удалось прочитать: %d. Список может быть неполным.",
        cloudCopy: "В iCloud: перемещение в Корзину удалит его и с других ваших устройств",
        sharedSpace: "Делит место с другим файлом, поэтому удаление освободит мало места или не освободит совсем",
        freesUpToFormat: "Освободит до %@",
        upToFormat: "До %@",
        removedUpToFormat: "Удалено до %@",
        lastUsedUnknown: "Последний запуск: неизвестно",
        runningNow: "Запущено сейчас",
        opensAtLogin: "Открывается при входе",
        footprintFormat: "Приложение %1$@ + данные %2$@",
        footprintPartial: "Без полного доступа к диску часть данных приложения не учитывается",
        startupBackgroundSection: "Объекты входа и фоновые объекты (только просмотр)",
        startupDaemonSection: "Общесистемные службы (только просмотр)",
        startupOpenSettings: "Настройки объектов входа…",
        startupHelperFormat: "Помощник входа %@",
        startupAgentFormat: "Фоновый агент %@",
        startupDaemonFormat: "Системная служба %@",
        startupDaemonSource: "Из /Library/LaunchDaemons. Для изменения нужны права администратора.",
        startupOn: "Вкл.",
        startupOff: "Выкл.",
        startupUnreadable: "Не удалось прочитать список объектов входа. Откройте настройки объектов входа, чтобы увидеть его."
    )

    static let es = CleanerSafetyStrings(
        inUseFormat: "En uso por %@",
        inUseSomeApp: "otra app",
        skippedInUseFormat: "No eliminado: sigue abierto en %@. Cierra la app y vuelve a intentarlo.",
        skippedProtected: "No eliminado: pertenece a un repositorio de código, una base de datos o un catálogo de fotos",
        fullDiskAccessNote: "Sin Acceso total al disco algunas carpetas no se pueden leer, así que pueden faltar archivos en esta lista.",
        unreadableFoldersFormat: "Carpetas omitidas porque no se pudieron leer: %d. Esta lista puede estar incompleta.",
        cloudCopy: "En iCloud: moverlo a la Papelera también lo elimina de tus otros dispositivos",
        sharedSpace: "Comparte su espacio con otro archivo, así que eliminarlo libera poco o nada",
        freesUpToFormat: "Libera hasta %@",
        upToFormat: "Hasta %@",
        removedUpToFormat: "Hasta %@ eliminados",
        lastUsedUnknown: "Último uso: desconocido",
        runningNow: "En ejecución ahora",
        opensAtLogin: "Se abre al iniciar sesión",
        footprintFormat: "App %1$@ + datos %2$@",
        footprintPartial: "Parte de los datos de la app no se cuenta sin Acceso total al disco",
        startupBackgroundSection: "Ítems de inicio e ítems en segundo plano (solo lectura)",
        startupDaemonSection: "Servicios de todo el sistema (solo lectura)",
        startupOpenSettings: "Ajustes de ítems de inicio…",
        startupHelperFormat: "Ayudante de inicio de %@",
        startupAgentFormat: "Agente en segundo plano de %@",
        startupDaemonFormat: "Servicio del sistema de %@",
        startupDaemonSource: "De /Library/LaunchDaemons. Cambiarlo requiere un administrador.",
        startupOn: "Activado",
        startupOff: "Desactivado",
        startupUnreadable: "No se pudo leer la lista de ítems de inicio. Abre los ajustes de ítems de inicio para verla."
    )

    static let sk = CleanerSafetyStrings(
        inUseFormat: "Používa ho %@",
        inUseSomeApp: "iná apka",
        skippedInUseFormat: "Neodstránené: stále otvorené v %@. Ukončite apku a skúste to znova.",
        skippedProtected: "Neodstránené: patrí do repozitára kódu, databázy alebo katalógu fotiek",
        fullDiskAccessNote: "Bez úplného prístupu k disku sa niektoré priečinky nedajú prečítať, takže v zozname môžu chýbať súbory.",
        unreadableFoldersFormat: "Vynechané priečinky, ktoré sa nedali prečítať: %d. Zoznam môže byť neúplný.",
        cloudCopy: "V iCloude: presunutím do Koša sa odstráni aj z vašich ďalších zariadení",
        sharedSpace: "Zdieľa miesto s iným súborom, takže jeho odstránenie uvoľní málo alebo nič",
        freesUpToFormat: "Uvoľní až %@",
        upToFormat: "Až %@",
        removedUpToFormat: "Odstránené až %@",
        lastUsedUnknown: "Naposledy použité: neznáme",
        runningNow: "Práve beží",
        opensAtLogin: "Otvára sa pri prihlásení",
        footprintFormat: "Apka %1$@ + dáta %2$@",
        footprintPartial: "Bez úplného prístupu k disku sa časť dát apky nezapočíta",
        startupBackgroundSection: "Položky pri prihlásení a položky na pozadí (len na prezeranie)",
        startupDaemonSection: "Celosystémové služby (len na prezeranie)",
        startupOpenSettings: "Nastavenia položiek pri prihlásení…",
        startupHelperFormat: "Pomocník prihlásenia pre %@",
        startupAgentFormat: "Agent na pozadí pre %@",
        startupDaemonFormat: "Systémová služba pre %@",
        startupDaemonSource: "Z /Library/LaunchDaemons. Zmena vyžaduje správcu.",
        startupOn: "Zapnuté",
        startupOff: "Vypnuté",
        startupUnreadable: "Zoznam položiek pri prihlásení sa nedal prečítať. Zobrazíte ho v nastaveniach položiek pri prihlásení."
    )

    static let de = CleanerSafetyStrings(
        inUseFormat: "Verwendet von %@",
        inUseSomeApp: "einer anderen App",
        skippedInUseFormat: "Nicht entfernt: Noch in %@ geöffnet. Beende die App und versuche es erneut.",
        skippedProtected: "Nicht entfernt: Gehört zu einem Code-Repository, einer Datenbank oder einem Fotokatalog",
        fullDiskAccessNote: "Ohne Festplattenvollzugriff können manche Ordner nicht gelesen werden, daher fehlen in dieser Liste eventuell Dateien.",
        unreadableFoldersFormat: "Übersprungene Ordner, die nicht gelesen werden konnten: %d. Diese Liste ist eventuell unvollständig.",
        cloudCopy: "In iCloud: Wird es in den Papierkorb gelegt, verschwindet es auch von deinen anderen Geräten",
        sharedSpace: "Teilt seinen Speicher mit einer anderen Datei, daher gibt das Entfernen wenig oder nichts frei",
        freesUpToFormat: "Gibt bis zu %@ frei",
        upToFormat: "Bis zu %@",
        removedUpToFormat: "Bis zu %@ entfernt",
        lastUsedUnknown: "Zuletzt verwendet: unbekannt",
        runningNow: "Läuft gerade",
        opensAtLogin: "Öffnet bei der Anmeldung",
        footprintFormat: "App %1$@ + Daten %2$@",
        footprintPartial: "Ohne Festplattenvollzugriff werden manche App-Daten nicht mitgezählt",
        startupBackgroundSection: "Anmeldeobjekte und Hintergrundobjekte (nur ansehen)",
        startupDaemonSection: "Systemweite Dienste (nur ansehen)",
        startupOpenSettings: "Einstellungen für Anmeldeobjekte…",
        startupHelperFormat: "Anmeldehelfer von %@",
        startupAgentFormat: "Hintergrundagent von %@",
        startupDaemonFormat: "Systemdienst von %@",
        startupDaemonSource: "Aus /Library/LaunchDaemons. Zum Ändern ist ein Administrator nötig.",
        startupOn: "Ein",
        startupOff: "Aus",
        startupUnreadable: "Die Liste der Anmeldeobjekte konnte nicht gelesen werden. Öffne die Einstellungen für Anmeldeobjekte, um sie zu sehen."
    )

    static let fr = CleanerSafetyStrings(
        inUseFormat: "Utilisé par %@",
        inUseSomeApp: "une autre app",
        skippedInUseFormat: "Non supprimé\u{00A0}: encore ouvert dans %@. Quittez l’app et réessayez.",
        skippedProtected: "Non supprimé\u{00A0}: fait partie d’un dépôt de code, d’une base de données ou d’un catalogue de photos",
        fullDiskAccessNote: "Sans l’Accès complet au disque, certains dossiers ne peuvent pas être lus, il peut donc manquer des fichiers dans cette liste.",
        unreadableFoldersFormat: "Dossiers ignorés car illisibles\u{00A0}: %d. Cette liste peut être incomplète.",
        cloudCopy: "Dans iCloud\u{00A0}: le placer dans la corbeille le supprime aussi de vos autres appareils",
        sharedSpace: "Partage son espace avec un autre fichier, le supprimer libère donc peu ou rien",
        freesUpToFormat: "Libère jusqu’à %@",
        upToFormat: "Jusqu’à %@",
        removedUpToFormat: "Jusqu’à %@ supprimés",
        lastUsedUnknown: "Dernière utilisation\u{00A0}: inconnue",
        runningNow: "En cours d’exécution",
        opensAtLogin: "S’ouvre à l’ouverture de session",
        footprintFormat: "App %1$@ + données %2$@",
        footprintPartial: "Sans l’Accès complet au disque, une partie des données de l’app n’est pas comptée",
        startupBackgroundSection: "Ouverture et éléments en arrière-plan (lecture seule)",
        startupDaemonSection: "Services de tout le système (lecture seule)",
        startupOpenSettings: "Réglages d’ouverture…",
        startupHelperFormat: "Assistant d’ouverture de %@",
        startupAgentFormat: "Agent en arrière-plan de %@",
        startupDaemonFormat: "Service système de %@",
        startupDaemonSource: "Depuis /Library/LaunchDaemons. Le modifier nécessite un administrateur.",
        startupOn: "Activé",
        startupOff: "Désactivé",
        startupUnreadable: "La liste des éléments d’ouverture n’a pas pu être lue. Ouvrez les réglages d’ouverture pour la voir."
    )

    static let it = CleanerSafetyStrings(
        inUseFormat: "In uso da %@",
        inUseSomeApp: "un’altra app",
        skippedInUseFormat: "Non rimosso: ancora aperto in %@. Chiudi l’app e riprova.",
        skippedProtected: "Non rimosso: fa parte di un repository di codice, di un database o di un catalogo di foto",
        fullDiskAccessNote: "Senza l’accesso completo al disco alcune cartelle non si possono leggere, quindi in questo elenco potrebbero mancare dei file.",
        unreadableFoldersFormat: "Cartelle saltate perché non leggibili: %d. Questo elenco potrebbe essere incompleto.",
        cloudCopy: "In iCloud: spostarlo nel Cestino lo rimuove anche dagli altri tuoi dispositivi",
        sharedSpace: "Condivide lo spazio con un altro file, quindi rimuoverlo libera poco o nulla",
        freesUpToFormat: "Libera fino a %@",
        upToFormat: "Fino a %@",
        removedUpToFormat: "Fino a %@ rimossi",
        lastUsedUnknown: "Ultimo utilizzo: sconosciuto",
        runningNow: "In esecuzione ora",
        opensAtLogin: "Si apre all’avvio della sessione",
        footprintFormat: "App %1$@ + dati %2$@",
        footprintPartial: "Senza l’accesso completo al disco una parte dei dati dell’app non viene contata",
        startupBackgroundSection: "Elementi login ed elementi in background (solo visualizzazione)",
        startupDaemonSection: "Servizi di sistema (solo visualizzazione)",
        startupOpenSettings: "Impostazioni elementi login…",
        startupHelperFormat: "Assistente di login di %@",
        startupAgentFormat: "Agente in background di %@",
        startupDaemonFormat: "Servizio di sistema di %@",
        startupDaemonSource: "Da /Library/LaunchDaemons. Per modificarlo serve un amministratore.",
        startupOn: "Attivo",
        startupOff: "Disattivo",
        startupUnreadable: "Impossibile leggere l’elenco degli elementi login. Apri le impostazioni degli elementi login per vederlo."
    )

    static let ja = CleanerSafetyStrings(
        inUseFormat: "%@が使用中",
        inUseSomeApp: "別のアプリ",
        skippedInUseFormat: "削除されていません：まだ%@で開かれています。アプリを終了してからやり直してください。",
        skippedProtected: "削除されていません：コードのリポジトリ、データベース、または写真カタログの一部です",
        fullDiskAccessNote: "フルディスクアクセスがないと一部のフォルダを読み込めないため、このリストにないファイルがある可能性があります。",
        unreadableFoldersFormat: "読み込めずにスキップしたフォルダ：%d。このリストは不完全な可能性があります。",
        cloudCopy: "iCloud内：ゴミ箱に入れると、ほかのデバイスからも削除されます",
        sharedSpace: "ほかのファイルと領域を共有しているため、削除してもほとんど空きません",
        freesUpToFormat: "最大%@を解放",
        upToFormat: "最大%@",
        removedUpToFormat: "最大%@を削除",
        lastUsedUnknown: "最終使用日時：不明",
        runningNow: "現在実行中",
        opensAtLogin: "ログイン時に開く",
        footprintFormat: "アプリ %1$@ + データ %2$@",
        footprintPartial: "フルディスクアクセスがないと、アプリのデータの一部は数えられません",
        startupBackgroundSection: "ログイン項目とバックグラウンド項目（表示のみ）",
        startupDaemonSection: "システム全体のサービス（表示のみ）",
        startupOpenSettings: "ログイン項目の設定…",
        startupHelperFormat: "%@のログインヘルパー",
        startupAgentFormat: "%@のバックグラウンドエージェント",
        startupDaemonFormat: "%@のシステムサービス",
        startupDaemonSource: "/Library/LaunchDaemonsから。変更には管理者が必要です。",
        startupOn: "オン",
        startupOff: "オフ",
        startupUnreadable: "ログイン項目のリストを読み込めませんでした。ログイン項目の設定を開いて確認してください。"
    )

    static let ko = CleanerSafetyStrings(
        inUseFormat: "%@에서 사용 중",
        inUseSomeApp: "다른 앱",
        skippedInUseFormat: "제거되지 않음: 아직 %@에서 열려 있습니다. 앱을 종료한 후 다시 시도하세요.",
        skippedProtected: "제거되지 않음: 코드 저장소, 데이터베이스 또는 사진 카탈로그의 일부입니다",
        fullDiskAccessNote: "전체 디스크 접근 권한이 없으면 일부 폴더를 읽을 수 없어 이 목록에 빠진 파일이 있을 수 있습니다.",
        unreadableFoldersFormat: "읽을 수 없어 건너뛴 폴더: %d. 이 목록은 불완전할 수 있습니다.",
        cloudCopy: "iCloud에 있음: 휴지통으로 옮기면 다른 기기에서도 제거됩니다",
        sharedSpace: "다른 파일과 공간을 공유하므로 제거해도 거의 확보되지 않습니다",
        freesUpToFormat: "최대 %@ 확보",
        upToFormat: "최대 %@",
        removedUpToFormat: "최대 %@ 제거됨",
        lastUsedUnknown: "마지막 사용: 알 수 없음",
        runningNow: "지금 실행 중",
        opensAtLogin: "로그인 시 열림",
        footprintFormat: "앱 %1$@ + 데이터 %2$@",
        footprintPartial: "전체 디스크 접근 권한이 없으면 일부 앱 데이터는 계산되지 않습니다",
        startupBackgroundSection: "로그인 항목 및 백그라운드 항목(보기 전용)",
        startupDaemonSection: "시스템 전체 서비스(보기 전용)",
        startupOpenSettings: "로그인 항목 설정…",
        startupHelperFormat: "%@의 로그인 도우미",
        startupAgentFormat: "%@의 백그라운드 에이전트",
        startupDaemonFormat: "%@의 시스템 서비스",
        startupDaemonSource: "/Library/LaunchDaemons에서 가져옴. 변경하려면 관리자가 필요합니다.",
        startupOn: "켬",
        startupOff: "끔",
        startupUnreadable: "로그인 항목 목록을 읽을 수 없습니다. 로그인 항목 설정을 열어 확인하세요."
    )

    static let zhHans = CleanerSafetyStrings(
        inUseFormat: "%@ 正在使用",
        inUseSomeApp: "另一个 App",
        skippedInUseFormat: "未移除：仍在 %@ 中打开。请退出该 App 后重试。",
        skippedProtected: "未移除：它属于代码仓库、数据库或照片目录",
        fullDiskAccessNote: "没有完全磁盘访问权限时，部分文件夹无法读取，因此此列表可能缺少文件。",
        unreadableFoldersFormat: "因无法读取而跳过的文件夹：%d。此列表可能不完整。",
        cloudCopy: "位于 iCloud：移到废纸篓也会将它从你的其他设备上移除",
        sharedSpace: "与另一个文件共享空间，因此移除它几乎不会释放空间",
        freesUpToFormat: "最多释放 %@",
        upToFormat: "最多 %@",
        removedUpToFormat: "最多已移除 %@",
        lastUsedUnknown: "上次使用：未知",
        runningNow: "正在运行",
        opensAtLogin: "登录时打开",
        footprintFormat: "App %1$@ + 数据 %2$@",
        footprintPartial: "没有完全磁盘访问权限时，部分 App 数据不会计入",
        startupBackgroundSection: "登录项与后台项目（仅查看）",
        startupDaemonSection: "系统级服务（仅查看）",
        startupOpenSettings: "登录项设置…",
        startupHelperFormat: "%@ 的登录助手",
        startupAgentFormat: "%@ 的后台代理",
        startupDaemonFormat: "%@ 的系统服务",
        startupDaemonSource: "来自 /Library/LaunchDaemons。更改它需要管理员权限。",
        startupOn: "开",
        startupOff: "关",
        startupUnreadable: "无法读取登录项列表。请打开登录项设置查看。"
    )

    static let zhTW = CleanerSafetyStrings(
        inUseFormat: "%@ 正在使用",
        inUseSomeApp: "另一個 App",
        skippedInUseFormat: "未移除：仍在 %@ 中開啟。請結束該 App 後再試一次。",
        skippedProtected: "未移除：它屬於程式碼儲存庫、資料庫或照片目錄",
        fullDiskAccessNote: "沒有完整磁碟取用權限時，部分資料夾無法讀取，因此此列表可能缺少檔案。",
        unreadableFoldersFormat: "因無法讀取而略過的資料夾：%d。此列表可能不完整。",
        cloudCopy: "位於 iCloud：移到垃圾桶也會將它從你的其他裝置上移除",
        sharedSpace: "與另一個檔案共用空間，因此移除它幾乎不會釋放空間",
        freesUpToFormat: "最多釋放 %@",
        upToFormat: "最多 %@",
        removedUpToFormat: "最多已移除 %@",
        lastUsedUnknown: "上次使用：未知",
        runningNow: "正在執行",
        opensAtLogin: "登入時開啟",
        footprintFormat: "App %1$@ + 資料 %2$@",
        footprintPartial: "沒有完整磁碟取用權限時，部分 App 資料不會計入",
        startupBackgroundSection: "登入項目與背景項目（僅檢視）",
        startupDaemonSection: "系統層級服務（僅檢視）",
        startupOpenSettings: "登入項目設定…",
        startupHelperFormat: "%@ 的登入輔助程式",
        startupAgentFormat: "%@ 的背景代理程式",
        startupDaemonFormat: "%@ 的系統服務",
        startupDaemonSource: "來自 /Library/LaunchDaemons。更改它需要管理者權限。",
        startupOn: "開啟",
        startupOff: "關閉",
        startupUnreadable: "無法讀取登入項目列表。請打開登入項目設定查看。"
    )

    static let zhHK = CleanerSafetyStrings(
        inUseFormat: "%@ 正在使用",
        inUseSomeApp: "另一個 App",
        skippedInUseFormat: "未移除：仍在 %@ 中開啟。請結束該 App 後再試一次。",
        skippedProtected: "未移除：它屬於程式碼儲存庫、資料庫或相片目錄",
        fullDiskAccessNote: "沒有完整磁碟存取權限時，部分資料夾無法讀取，因此此列表可能缺少檔案。",
        unreadableFoldersFormat: "因無法讀取而略過的資料夾：%d。此列表可能不完整。",
        cloudCopy: "位於 iCloud：移到垃圾桶亦會將它從你的其他裝置上移除",
        sharedSpace: "與另一個檔案共用空間，因此移除它幾乎不會釋放空間",
        freesUpToFormat: "最多釋放 %@",
        upToFormat: "最多 %@",
        removedUpToFormat: "最多已移除 %@",
        lastUsedUnknown: "上次使用：未知",
        runningNow: "正在執行",
        opensAtLogin: "登入時開啟",
        footprintFormat: "App %1$@ + 資料 %2$@",
        footprintPartial: "沒有完整磁碟存取權限時，部分 App 資料不會計入",
        startupBackgroundSection: "登入項目與背景項目（僅檢視）",
        startupDaemonSection: "系統層級服務（僅檢視）",
        startupOpenSettings: "登入項目設定…",
        startupHelperFormat: "%@ 的登入輔助程式",
        startupAgentFormat: "%@ 的背景代理程式",
        startupDaemonFormat: "%@ 的系統服務",
        startupDaemonSource: "來自 /Library/LaunchDaemons。更改它需要管理員權限。",
        startupOn: "開啟",
        startupOff: "關閉",
        startupUnreadable: "無法讀取登入項目列表。請打開登入項目設定查看。"
    )

    static let uk = CleanerSafetyStrings(
        inUseFormat: "Використовується: %@",
        inUseSomeApp: "інша програма",
        skippedInUseFormat: "Не вилучено: файл досі відкритий у %@. Закрийте програму й повторіть.",
        skippedProtected: "Не вилучено: файл належить до репозиторію коду, бази даних або каталогу фотографій",
        fullDiskAccessNote: "Без повного доступу до диска деякі папки неможливо прочитати, тож у списку можуть бути не всі файли.",
        unreadableFoldersFormat: "Пропущено папок, які не вдалося прочитати: %d. Список може бути неповним.",
        cloudCopy: "В iCloud: переміщення в Смітник вилучить його й з інших ваших пристроїв",
        sharedSpace: "Ділить місце з іншим файлом, тож вилучення звільнить мало місця або не звільнить зовсім",
        freesUpToFormat: "Звільнить до %@",
        upToFormat: "До %@",
        removedUpToFormat: "Вилучено до %@",
        lastUsedUnknown: "Останній запуск: невідомо",
        runningNow: "Запущено зараз",
        opensAtLogin: "Відкривається під час входу",
        footprintFormat: "Програма %1$@ + дані %2$@",
        footprintPartial: "Без повного доступу до диска частина даних програми не враховується",
        startupBackgroundSection: "Елементи входу та фонові елементи (лише перегляд)",
        startupDaemonSection: "Загальносистемні служби (лише перегляд)",
        startupOpenSettings: "Параметри елементів входу…",
        startupHelperFormat: "Помічник входу %@",
        startupAgentFormat: "Фоновий агент %@",
        startupDaemonFormat: "Системна служба %@",
        startupDaemonSource: "З /Library/LaunchDaemons. Для змін потрібні права адміністратора.",
        startupOn: "Увімк.",
        startupOff: "Вимк.",
        startupUnreadable: "Не вдалося прочитати список елементів входу. Відкрийте параметри елементів входу, щоб побачити його."
    )
}
