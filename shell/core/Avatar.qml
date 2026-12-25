import QtQuick
import qs.core
import qs.services

// The user's picture, as a RoundImage, or a user icon when there is none.
// Usage: Avatar { size: 56 * uiScale }
RoundImage {
    source: AvatarService.hasAvatar ? "file://" + AvatarService.avatarPath : ""
    icon: "user"
}
