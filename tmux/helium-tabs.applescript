on replaceText(sourceText, findText, replacementText)
    set savedDelimiters to AppleScript's text item delimiters
    set AppleScript's text item delimiters to findText
    set textParts to text items of sourceText
    set AppleScript's text item delimiters to replacementText
    set sourceText to textParts as text
    set AppleScript's text item delimiters to savedDelimiters
    return sourceText
end replaceText

on cleanField(sourceValue)
    set valueText to sourceValue as text
    set valueText to my replaceText(valueText, ASCII character 9, " ")
    set valueText to my replaceText(valueText, ASCII character 10, " ")
    set valueText to my replaceText(valueText, ASCII character 13, " ")
    if valueText is "" then set valueText to "(untitled)"
    return valueText
end cleanField

on listTabs()
    set activeRows to ""
    set inactiveRows to ""
    set fieldSeparator to ASCII character 9

    tell application "Helium"
        -- Helium returns windows front-to-back. Put each window's active tab
        -- first, then list the other tabs in their normal tab-strip order.
        repeat with browserWindow in every window
            set heliumWindowId to my cleanField(id of browserWindow)
            set activeTabIndex to active tab index of browserWindow
            set tabIndex to 0

            repeat with browserTab in every tab of browserWindow
                set tabIndex to tabIndex + 1
                set tabId to my cleanField(id of browserTab)
                set tabTitle to my cleanField(title of browserTab)
                set tabURL to my cleanField(URL of browserTab)
                set windowLabel to "Window " & (index of browserWindow as text)

                if tabIndex is activeTabIndex then
                    set marker to "● Active"
                    set activeRows to activeRows & marker & fieldSeparator & tabTitle & fieldSeparator & tabURL & fieldSeparator & windowLabel & fieldSeparator & heliumWindowId & fieldSeparator & tabId & fieldSeparator & (tabIndex as text) & linefeed
                else
                    set marker to "  Tab"
                    set inactiveRows to inactiveRows & marker & fieldSeparator & tabTitle & fieldSeparator & tabURL & fieldSeparator & windowLabel & fieldSeparator & heliumWindowId & fieldSeparator & tabId & fieldSeparator & (tabIndex as text) & linefeed
                end if
            end repeat
        end repeat
    end tell

    return activeRows & inactiveRows
end listTabs

on selectTab(windowIdValue, tabIdValue)
    tell application "Helium"
        set targetWindow to first window whose id is windowIdValue
        set targetTab to first tab of targetWindow whose id is tabIdValue
        set index of targetWindow to 1
        select targetTab
        activate
    end tell
end selectTab

on run argv
    if (count of argv) is 1 and item 1 of argv is "list" then
        return my listTabs()
    else if (count of argv) is 3 and item 1 of argv is "select" then
        my selectTab(item 2 of argv, item 3 of argv)
        return ""
    else
        error "Usage: helium-tabs.applescript list | select <window-id> <tab-id>"
    end if
end run
