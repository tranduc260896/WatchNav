import bridge from '../../common/bridge.js';

var ARROWS = ['↑', '↖', '←', '↙', '↗', '→', '↘', '↺', '⟳', '↑', '★', '↑'];

function formatDist(m) {
    if (m < 1000) {
        return Math.max(0, Math.round(m)) + ' m';
    }
    return (m / 1000).toFixed(1) + ' km';
}

function vibrate(level) {
    if (!level || level <= 0) {
        return;
    }
    try {
        var vib = requireModule('@system.vibrator');
        if (vib && vib.vibrate) {
            vib.vibrate({ mode: level >= 2 ? 'long' : 'short' });
        }
    } catch (e) {}
}

function keepScreenOn(enabled) {
    try {
        var br = requireModule('@system.brightness');
        if (br && br.setKeepScreenOn) {
            br.setKeepScreenOn({ keepScreenOn: enabled });
        }
    } catch (e) {}
}

export default {
    data: {
        useCanvasA: true,
        arrow: '↑',
        distanceText: 'San sang',
        roadText: 'Mo VietWatchNav tren iPhone',
        etaText: '--:--',
        pendingPts: null,
        pendingTurn: null
    },

    onInit: function () {
        keepScreenOn(true);
        var self = this;
        bridge.listen(function (pkt) {
            self.handlePacket(pkt);
        });
        bridge.start(function (problem) {
            if (problem) {
                self.roadText = 'BLE: ' + problem;
                return;
            }
            self.roadText = 'Cho chi duong tu iPhone...';
            bridge.send({ t: 'ping' }, function () {});
        });
    },

    onReady: function () {
        this.drawMiniMap(null, null);
    },

    onDestroy: function () {
        keepScreenOn(false);
        bridge.listen(null);
    },

    handlePacket: function (pkt) {
        if (!pkt || !pkt.t) {
            return;
        }
        if (pkt.t === 'stop') {
            this.arrow = '↑';
            this.distanceText = 'Da dung';
            this.roadText = 'Cho chuyen di moi';
            this.etaText = '--:--';
            this.swapAndDraw(null, null);
            return;
        }
        if (pkt.t === 'pong') {
            this.roadText = 'Da ket noi iPhone!';
            return;
        }
        if (pkt.t !== 'nav') {
            return;
        }

        var ic = pkt.ic || 0;
        this.arrow = (ic >= 0 && ic < ARROWS.length) ? ARROWS[ic] : '↑';
        this.distanceText = (pkt.st === 3) ? 'Den noi' : formatDist(pkt.d || 0);
        this.roadText = pkt.rd || '';
        this.etaText = formatDist(pkt.td || 0) + ' • ' + (pkt.eta || '--:--');

        vibrate(pkt.vib || 0);
        this.swapAndDraw(pkt.pts || null, pkt.tn || null);
    },

    swapAndDraw: function (pts, tn) {
        var self = this;
        this.pendingPts = pts;
        this.pendingTurn = tn;
        this.useCanvasA = !this.useCanvasA;
        setTimeout(function () {
            self.drawMiniMap(self.pendingPts, self.pendingTurn);
        }, 30);
    },

    drawMiniMap: function (pts, tn) {
        var refName = this.useCanvasA ? 'canvasA' : 'canvasB';
        var el = this.$refs[refName];
        if (!el || !el.getContext) {
            return;
        }
        var ctx = el.getContext('2d');
        if (!ctx) {
            return;
        }

        // 1. Subtle radar range circle
        ctx.beginPath();
        ctx.lineWidth = 1;
        ctx.strokeStyle = '#1e293b';
        ctx.arc(120, 176, 78, 0, 6.2832);
        ctx.stroke();

        // 2. Route vector polyline (flat [x0, y0, x1, y1, ...])
        if (pts && pts.length >= 4) {
            ctx.beginPath();
            ctx.lineWidth = 8;
            ctx.strokeStyle = '#10b981';
            ctx.moveTo(pts[0], pts[1]);
            for (var i = 2; i < pts.length - 1; i += 2) {
                ctx.lineTo(pts[i], pts[i + 1]);
            }
            ctx.stroke();
        }

        // 3. Next turn marker (amber dot)
        if (tn && tn.length >= 2) {
            ctx.beginPath();
            ctx.fillStyle = '#facc15';
            ctx.arc(tn[0], tn[1], 7, 0, 6.2832);
            ctx.fill();
        }

        // 4. User heading-up arrow at (120, 176)
        ctx.beginPath();
        ctx.fillStyle = '#ffffff';
        ctx.moveTo(120, 162);
        ctx.lineTo(109, 186);
        ctx.lineTo(120, 180);
        ctx.lineTo(131, 186);
        ctx.closePath();
        ctx.fill();
    }
};
