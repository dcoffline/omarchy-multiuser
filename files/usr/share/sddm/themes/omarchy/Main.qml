import QtQuick
import QtQuick.Layouts

Rectangle {
  id: root

  width: 1920
  height: 1080

  // Theme colors — loaded dynamically from /var/lib/omarchy/login/colors
  // (written automatically whenever the Omarchy theme changes), falling back
  // to theme.conf / Tokyo Night defaults.
  property color bgColor: config.Background || "#1a1b26"
  property color fgColor: config.Foreground || "#c0caf5"
  property color accentColor: config.Accent || "#a8cd76"
  property color errorColor: config.Error || "#f7768e"
  readonly property string uiFont: config.Font || "JetBrainsMono Nerd Font"

  readonly property bool isLightTheme: bgColor.hslLightness > 0.5
  readonly property color surfaceColor: isLightTheme ? Qt.darker(bgColor, 1.07) : Qt.lighter(bgColor, 1.32)
  readonly property color surfaceHoverColor: isLightTheme ? Qt.darker(bgColor, 1.12) : Qt.lighter(bgColor, 1.55)
  readonly property color subtleBorderColor: Qt.rgba(fgColor.r, fgColor.g, fgColor.b, 0.18)
  readonly property color mutedFgColor: Qt.rgba(fgColor.r, fgColor.g, fgColor.b, 0.55)

  color: bgColor

  property int selectedUserIndex: 0
  property string selectedUserName: ""
  property int selectedSessionIndex: sessionModel ? Math.max(0, sessionModel.lastIndex) : 0
  property bool authenticating: false
  property bool revealPassword: false
  property string statusMessage: ""
  property bool hasError: false

  property string timeText: Qt.formatDateTime(new Date(), "HH:mm")
  property string dateText: Qt.formatDateTime(new Date(), "ddd, MMM d")

  function loadOmarchyColors() {
    var path = config.ColorsFile || "/var/lib/omarchy/login/colors"
    var xhr = new XMLHttpRequest()
    xhr.open("GET", "file://" + path, false)
    try {
      xhr.send()
      if ((xhr.status === 200 || xhr.status === 0) && xhr.responseText) {
        var lines = xhr.responseText.split("\n")
        for (var i = 0; i < lines.length; i++) {
          var match = /^(background|foreground|accent|error)=(#[0-9a-fA-F]{6})$/.exec(lines[i].trim())
          if (!match) continue
          if (match[1] === "background") bgColor = match[2]
          else if (match[1] === "foreground") fgColor = match[2]
          else if (match[1] === "accent") accentColor = match[2]
          else if (match[1] === "error") errorColor = match[2]
        }
      }
    } catch (e) {
      // Keep theme.conf / Tokyo Night fallback colors
    }
  }

  function userNameAt(idx) {
    if (!userModel || idx < 0 || idx >= userModel.count) return ""
    var mi = userModel.index(idx, 0)
    // Role 257 is UserModel::NameRole in SDDM; fall back to Qt.DisplayRole (0)
    var name = userModel.data(mi, 257)
    if (!name) name = userModel.data(mi, 0)
    return name ? String(name) : ""
  }

  function sessionNameAt(idx) {
    if (!sessionModel || idx < 0 || idx >= sessionModel.count) return "Session"
    var mi = sessionModel.index(idx, 0)
    // SessionModel::NameRole is Qt.UserRole + 4 (260); Qt.DisplayRole (0) also returns name
    var name = sessionModel.data(mi, 260)
    if (!name) name = sessionModel.data(mi, 0)
    return name ? String(name) : "Session"
  }

  function initSelections() {
    if (userModel && userModel.count > 0) {
      var target = userModel.lastIndex
      if (target < 0 || target >= userModel.count) {
        target = 0
        if (userModel.lastUser) {
          for (var i = 0; i < userModel.count; i++) {
            if (userNameAt(i) === userModel.lastUser) {
              target = i
              break
            }
          }
        }
      }
      selectUser(target)
    }
    if (sessionModel && sessionModel.count > 0) {
      selectedSessionIndex = (sessionModel.lastIndex >= 0 && sessionModel.lastIndex < sessionModel.count)
        ? sessionModel.lastIndex
        : 0
    }
  }

  function selectUser(idx) {
    if (!userModel || userModel.count === 0) return
    var wrapped = ((idx % userModel.count) + userModel.count) % userModel.count
    selectedUserIndex = wrapped
    selectedUserName = userNameAt(wrapped)
    hasError = false
    statusMessage = ""
    passwordField.text = ""
    passwordField.forceActiveFocus()
  }

  function cycleSession() {
    if (!sessionModel || sessionModel.count <= 1) return
    selectedSessionIndex = (selectedSessionIndex + 1) % sessionModel.count
    passwordField.forceActiveFocus()
  }

  function submitLogin() {
    if (authenticating || !selectedUserName) return
    authenticating = true
    hasError = false
    statusMessage = "Signing in..."
    sddm.login(selectedUserName, passwordField.text, selectedSessionIndex)
  }

  Component.onCompleted: {
    loadOmarchyColors()
    initSelections()
    passwordField.forceActiveFocus()
  }

  Timer {
    interval: 1000
    running: true
    repeat: true
    onTriggered: {
      var now = new Date()
      root.timeText = Qt.formatDateTime(now, "HH:mm")
      root.dateText = Qt.formatDateTime(now, "ddd, MMM d")
    }
  }

  Connections {
    target: sddm
    function onLoginFailed() {
      root.authenticating = false
      root.hasError = true
      root.statusMessage = "Incorrect password"
      passwordField.text = ""
      shakeAnim.restart()
      passwordField.forceActiveFocus()
    }
    function onLoginSucceeded() {
      root.authenticating = false
      root.hasError = false
      root.statusMessage = ""
    }
  }

  // Subtle top-right clock
  Column {
    anchors.top: parent.top
    anchors.right: parent.right
    anchors.topMargin: 32
    anchors.rightMargin: 40
    spacing: 2

    Text {
      anchors.right: parent.right
      text: root.timeText
      color: root.fgColor
      font.family: root.uiFont
      font.pixelSize: 22
      font.weight: Font.Medium
    }

    Text {
      anchors.right: parent.right
      text: root.dateText
      color: root.mutedFgColor
      font.family: root.uiFont
      font.pixelSize: 13
    }
  }

  // Centered Omarchy login stack
  Column {
    id: centerStack
    anchors.centerIn: parent
    anchors.verticalCenterOffset: -24
    spacing: 32

    Logo {
      id: wordmark
      anchors.horizontalCenter: parent.horizontalCenter
      width: Math.min(440, Math.round(root.width * 0.36))
      color: root.accentColor
    }

    // User selector pills
    Flow {
      id: userRow
      anchors.horizontalCenter: parent.horizontalCenter
      width: Math.min(implicitWidth, 640)
      spacing: 12

      Repeater {
        model: userModel

        delegate: Rectangle {
          id: userPill
          required property int index
          required property string name

          readonly property bool isSelected: index === root.selectedUserIndex
          readonly property bool isHovered: pillMouse.containsMouse

          height: 40
          width: Math.max(96, userLabel.implicitWidth + 36)
          radius: 8
          color: isSelected
            ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.16)
            : (isHovered ? root.surfaceHoverColor : root.surfaceColor)
          border.width: isSelected ? 2 : 1
          border.color: isSelected ? root.accentColor : root.subtleBorderColor

          Behavior on color { ColorAnimation { duration: 120 } }
          Behavior on border.color { ColorAnimation { duration: 120 } }

          Text {
            id: userLabel
            anchors.centerIn: parent
            text: userPill.name
            color: userPill.isSelected ? root.fgColor : root.mutedFgColor
            font.family: root.uiFont
            font.pixelSize: 14
            font.weight: userPill.isSelected ? Font.DemiBold : Font.Normal
          }

          MouseArea {
            id: pillMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.selectUser(userPill.index)
          }
        }
      }
    }

    // Omarchy-style password field with error shake
    Item {
      anchors.horizontalCenter: parent.horizontalCenter
      width: 380
      height: 56

      Rectangle {
        id: inputBox
        anchors.fill: parent
        radius: 8
        color: root.surfaceColor
        border.width: 2
        border.color: root.hasError
          ? root.errorColor
          : (passwordField.activeFocus ? root.accentColor : root.subtleBorderColor)

        transform: Translate { id: shakeTransform; x: 0 }

        SequentialAnimation {
          id: shakeAnim
          NumberAnimation { target: shakeTransform; property: "x"; to: -10; duration: 45 }
          NumberAnimation { target: shakeTransform; property: "x"; to: 10; duration: 45 }
          NumberAnimation { target: shakeTransform; property: "x"; to: -7; duration: 45 }
          NumberAnimation { target: shakeTransform; property: "x"; to: 7; duration: 45 }
          NumberAnimation { target: shakeTransform; property: "x"; to: 0; duration: 45 }
        }

        Text {
          anchors.centerIn: parent
          text: "Enter password"
          color: root.mutedFgColor
          font.family: root.uiFont
          font.pixelSize: 15
          visible: passwordField.text.length === 0 && !root.authenticating
        }

        TextInput {
          id: passwordField
          anchors.left: parent.left
          anchors.right: revealBtn.left
          anchors.verticalCenter: parent.verticalCenter
          anchors.leftMargin: 44
          anchors.rightMargin: 8
          enabled: !root.authenticating
          focus: true
          horizontalAlignment: TextInput.AlignHCenter
          verticalAlignment: TextInput.AlignVCenter
          color: root.fgColor
          selectionColor: root.accentColor
          selectedTextColor: root.bgColor
          font.family: root.uiFont
          font.pixelSize: root.revealPassword ? 16 : 18
          font.letterSpacing: root.revealPassword ? 0 : 4
          echoMode: root.revealPassword ? TextInput.Normal : TextInput.Password
          passwordCharacter: "●"
          clip: true

          onTextEdited: {
            if (root.hasError) {
              root.hasError = false
              root.statusMessage = ""
            }
          }

          Keys.onReturnPressed: root.submitLogin()
          Keys.onEnterPressed: root.submitLogin()
          Keys.onEscapePressed: {
            text = ""
            root.hasError = false
            root.statusMessage = ""
          }
          Keys.onTabPressed: function(event) {
            if (event.modifiers & Qt.ControlModifier) {
              root.selectUser(root.selectedUserIndex + 1)
            } else {
              root.revealPassword = !root.revealPassword
            }
            event.accepted = true
          }
          Keys.onLeftPressed: function(event) {
            if (text.length === 0) {
              root.selectUser(root.selectedUserIndex - 1)
              event.accepted = true
            }
          }
          Keys.onRightPressed: function(event) {
            if (text.length === 0) {
              root.selectUser(root.selectedUserIndex + 1)
              event.accepted = true
            }
          }
        }

        // Subtle show/hide password toggle
        Rectangle {
          id: revealBtn
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          anchors.rightMargin: 10
          width: 32
          height: 32
          radius: 6
          color: revealMouse.containsMouse ? root.surfaceHoverColor : "transparent"

          Text {
            anchors.centerIn: parent
            text: root.revealPassword ? "󰈉" : "󰈈"
            color: root.revealPassword ? root.accentColor : root.mutedFgColor
            font.family: root.uiFont
            font.pixelSize: 16
          }

          MouseArea {
            id: revealMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              root.revealPassword = !root.revealPassword
              passwordField.forceActiveFocus()
            }
          }
        }
      }
    }

    // Status / hint line
    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      height: 20
      text: root.statusMessage.length > 0
        ? root.statusMessage
        : (userModel && userModel.count > 1 ? "← / → switch user  ·  Enter sign in" : "Enter sign in")
      color: root.hasError ? root.errorColor : root.mutedFgColor
      font.family: root.uiFont
      font.pixelSize: 12
    }
  }

  // Bottom bar: session switcher (left) + power actions (right)
  Item {
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    anchors.leftMargin: 36
    anchors.rightMargin: 36
    anchors.bottomMargin: 28
    height: 36

    // Session selector pill
    Rectangle {
      id: sessionBtn
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      height: 34
      width: sessionLabel.implicitWidth + 28
      radius: 6
      color: sessionMouse.containsMouse ? root.surfaceHoverColor : root.surfaceColor
      border.width: 1
      border.color: root.subtleBorderColor

      Text {
        id: sessionLabel
        anchors.centerIn: parent
        text: root.sessionNameAt(root.selectedSessionIndex)
        color: root.mutedFgColor
        font.family: root.uiFont
        font.pixelSize: 12
      }

      MouseArea {
        id: sessionMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.cycleSession()
      }
    }

    // Power controls
    Row {
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      spacing: 10

      Repeater {
        model: [
          { label: "Sleep", icon: "󰤄", enabled: sddm.canSuspend, action: "suspend" },
          { label: "Restart", icon: "󰜉", enabled: sddm.canReboot, action: "reboot" },
          { label: "Shut down", icon: "󰐥", enabled: sddm.canPowerOff, action: "powerOff" }
        ]

        delegate: Rectangle {
          id: powerBtn
          required property var modelData
          visible: modelData.enabled
          height: 34
          width: powerText.implicitWidth + 24
          radius: 6
          color: powerMouse.containsMouse ? root.surfaceHoverColor : root.surfaceColor
          border.width: 1
          border.color: root.subtleBorderColor

          Text {
            id: powerText
            anchors.centerIn: parent
            text: powerBtn.modelData.icon + " " + powerBtn.modelData.label
            color: powerMouse.containsMouse ? root.fgColor : root.mutedFgColor
            font.family: root.uiFont
            font.pixelSize: 12
          }

          MouseArea {
            id: powerMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              if (powerBtn.modelData.action === "suspend") sddm.suspend()
              else if (powerBtn.modelData.action === "reboot") sddm.reboot()
              else if (powerBtn.modelData.action === "powerOff") sddm.powerOff()
            }
          }
        }
      }
    }
  }
}
