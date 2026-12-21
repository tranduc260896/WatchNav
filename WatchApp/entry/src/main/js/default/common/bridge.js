// JerryScript-safe Wear Engine P2P bridge for Huawei Watch GT 4 (Lite Wearable)
// Uses requireModule inside try/catch so OpenHarmony lite compiler never throws on import.

var p2pClient = null;
var messageCallback = null;

function loadWearEngine() {
    try {
        return requireModule('@system.wearengine');
    } catch (e) {
        console.error('WearEngine module unavailable: ' + e);
        return null;
    }
}

export default {
    start: function (peerPkgName, peerFingerPrint, onMessage) {
        messageCallback = onMessage;
        var we = loadWearEngine();
        if (!we || !we.P2pClient) {
            return false;
        }
        try {
            p2pClient = new we.P2pClient();
            if (peerPkgName) {
                p2pClient.setPeerPkgName(peerPkgName);
            }
            if (peerFingerPrint) {
                p2pClient.setPeerFingerPrint(peerFingerPrint);
            }
            p2pClient.registerReceiver({
                onSuccess: function () {
                    console.info('VietWatchNav P2P receiver registered');
                },
                onFailure: function () {
                    console.error('VietWatchNav P2P receiver register failed');
                },
                onReceiveMessage: function (data) {
                    if (!messageCallback || !data) {
                        return;
                    }
                    try {
                        var raw = (typeof data === 'string') ? data : (data.message || '');
                        if (raw) {
                            messageCallback(JSON.parse(raw));
                        }
                    } catch (err) {
                        console.error('JSON parse error: ' + err);
                    }
                }
            });
            return true;
        } catch (e) {
            console.error('P2P init error: ' + e);
            return false;
        }
    },

    stop: function () {
        if (p2pClient && p2pClient.unregisterReceiver) {
            try {
                p2pClient.unregisterReceiver({
                    onSuccess: function () {},
                    onFailure: function () {}
                });
            } catch (e) {}
        }
        p2pClient = null;
        messageCallback = null;
    }
};
