pragma Singleton
import QtQuick
import org.kde.kconfig as KConfig

Item {
    readonly property KConfig config: KConfig.KConfig {
        group: "Account"
    }

    property string serverUrl:  config.readEntry("serverUrl",
                                                 "https://demo.audiobookshelf.com")
    property string username:   config.readEntry("username", "")
    property string token:      config.readEntry("token", "")

    onServerUrlChanged: config.writeEntry("serverUrl", serverUrl)
    onUsernameChanged:  config.writeEntry("username", username)
    onTokenChanged:     config.writeEntry("token", token)

    readonly property bool loggedIn: token !== ""
}
