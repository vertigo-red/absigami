pragma Singleton
import QtQuick
import org.kde.kconfig as KConfig

Item {
    readonly property KConfig config_account: KConfig.KConfig {
        group: "Account"
    }

    property string serverUrl:  config_account.readEntry("serverUrl",
                                                          "https://demo.audiobookshelf.com")
    property string username:   config_account.readEntry("username", "")

    onServerUrlChanged: { config_account.writeEntry("serverUrl", serverUrl); config_account.sync() }
    onUsernameChanged:  { config_account.writeEntry("username", username); config_account.sync() }
}
