import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Layouts
import QtWebEngine
import org.kde.kirigami as Kirigami

Kirigami.Page {
    id: root
    title: qsTr("SSO Login")

    property string serverUrl: ""
    property string webPath: ""
    property bool loginCompleted: false
    property int checkCounter: 0

    function tryExtractToken() {
        if (loginCompleted) return
        var urlStr = webView.url.toString()

        var idx = urlStr.indexOf("accessToken=")
        if (idx < 0) idx = urlStr.indexOf("setToken=")
        if (idx < 0) return

        var start = idx + (urlStr.indexOf("accessToken=") >= 0 ? 12 : 9)
        var end = urlStr.indexOf("&", start)
        if (end < 0) end = urlStr.length
        var val = urlStr.substring(start, end)
        var qIdx = val.indexOf("#")
        if (qIdx >= 0) val = val.substring(0, qIdx)
        var token = decodeURIComponent(val.replace(/\+/g, " "))

        if (token) {
            loginCompleted = true
            webView.stop()
            Api.completeOidcLogin(token)
        }
    }

    function injectTokenCheck() {
        if (loginCompleted) return
        var urlStr = webView.url.toString()
        if (urlStr.indexOf(serverUrl) !== 0) return

        checkCounter++
        var currentCheck = checkCounter
        webView.runJavaScript([
            "(function() {",
            "  try {",
            "    var t = localStorage.getItem('token');",
            "    if (t) return JSON.stringify({token: t});",
            "    for (var k in localStorage) {",
            "      try {",
            "        var v = JSON.parse(localStorage.getItem(k));",
            "        if (v && v.token) return JSON.stringify({token: v.token});",
            "        if (v && v.user && v.user.auth && v.user.auth.token)",
            "          return JSON.stringify({token: v.user.auth.token, refreshToken: v.user.auth.refreshToken});",
            "      } catch(e) {}",
            "    }",
            "    if (window.__INITIAL_STATE__ && window.__INITIAL_STATE__.user",
            "        && window.__INITIAL_STATE__.user.user",
            "        && window.__INITIAL_STATE__.user.user.auth)",
            "      return JSON.stringify({",
            "        token: window.__INITIAL_STATE__.user.user.auth.token || ''",
            "      });",
            "  } catch(e) {}",
            "  return '';",
            "})()"
        ].join("\n"), function(result) {
            if (loginCompleted || currentCheck !== checkCounter) return
            if (result && result !== "null" && result !== '""') {
                try {
                    var data = JSON.parse(result)
                    if (data.token) {
                        loginCompleted = true
                        webView.stop()
                        Api.completeOidcLogin(data.token, data.refreshToken || "")
                    }
                } catch(e) {}
            }
        })
    }

    WebEngineView {
        id: webView
        anchors.fill: parent

        url: serverUrl + webPath + "/login"

        onUrlChanged: {
            tryExtractToken()
        }

        onLoadingChanged: function(load) {
            if (loginCompleted) return
            if (load.status === WebEngineView.LoadSucceededStatus) {
                injectTokenCheck()
            }
        }

        onJavaScriptConsoleMessage: function(level, message, line, source) {
            if (level !== WebEngineView.InfoMessageLevel)
                console.log("OIDC page:", message)
        }
    }

    Connections {
        target: Api
        function onLoginError(msg) {
            if (loginCompleted) {
                loginCompleted = false
                errorBanner.text = msg
                errorBanner.visible = true
            }
        }
    }

    Kirigami.InlineMessage {
        id: errorBanner
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            margins: Kirigami.Units.smallSpacing
        }
        type: Kirigami.MessageType.Error
        visible: false
        showCloseButton: true
        onVisibleChanged: if (!visible) loginCompleted = false
    }

    footer: Controls.ToolBar {
        RowLayout {
            anchors.fill: parent
            Controls.ToolButton {
                icon.name: "go-previous"
                text: qsTr("Back")
                display: Controls.AbstractButton.TextBesideIcon
                onClicked: pageStack.pop()
            }
            Item { Layout.fillWidth: true }
            Controls.Label {
                text: qsTr("Sign in with your OpenID provider")
                color: Kirigami.Theme.disabledTextColor
            }
            Item { Layout.fillWidth: true }
        }
    }
}
