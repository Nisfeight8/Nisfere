import QtQuick
import qs.core
import qs.services

// Docker's trouble, on every tab: that Docker can't be reached
// (errorMessage, from the poll) or the last action that failed, with its
// reason. An action's error can be dismissed and goes by itself after a
// while (see DockerService.lastActionError).
Banner {
    readonly property bool _actionError: DockerService.errorMessage === ""

    visible: DockerService.errorMessage !== "" || DockerService.lastActionError !== ""
    dismissible: _actionError
    text: _actionError ? (DockerService.lastActionErrorAction !== "" ? DockerService.lastActionErrorAction + ": " : "") + DockerService.lastActionError : DockerService.errorMessage
    onDismissed: DockerService.clearActionError()
}
