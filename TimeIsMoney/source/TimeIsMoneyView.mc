import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.WatchUi;

// Cadran "Time Is Money".
// Le fond (papier, chiffres romains, carré, tag rouge) est une image
// générée par tools/make_dial.py ; les aiguilles sont dessinées ici.
class TimeIsMoneyView extends WatchUi.WatchFace {

    const C_STEEL  = 0xC8CCD2;   // acier poli
    const C_EDGE   = 0x464A50;   // liseré des aiguilles
    const C_LUME   = 0xFAFAF8;   // insert blanc lumineux
    const C_SHADOW = 0x969490;   // ombre portée sur le cadran
    const C_SEC    = 0x6E7074;   // trotteuse

    var _dial as WatchUi.BitmapResource or Null = null;
    var _isAwake as Boolean = true;
    var _s as Float = 1.0;
    var _cx as Float = 195.0;
    var _cy as Float = 195.0;

    function initialize() {
        WatchFace.initialize();
    }

    function onLayout(dc as Dc) as Void {
        _s = dc.getWidth() / 390.0;
        _cx = dc.getWidth() / 2.0;
        _cy = dc.getHeight() / 2.0;
    }

    function onShow() as Void {
        _dial = WatchUi.loadResource(Rez.Drawables.Dial) as WatchUi.BitmapResource;
    }

    function onHide() as Void {
        _dial = null;
    }

    function onExitSleep() as Void {
        _isAwake = true;
        WatchUi.requestUpdate();
    }

    function onEnterSleep() as Void {
        _isAwake = false;
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Dc) as Void {
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        var clock = System.getClockTime();
        var minA = clock.min * 6.0 + clock.sec * 0.1;
        var hourA = (clock.hour % 12) * 30.0 + clock.min * 0.5;

        if (!_isAwake) {
            drawSleep(dc, hourA, minA);
            return;
        }

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        if (_dial != null) {
            dc.drawBitmap(0, 0, _dial);
        }

        drawHand(dc, hourA, 102.0 * _s, 6.0 * _s);
        drawHand(dc, minA, 160.0 * _s, 5.0 * _s);
        drawSeconds(dc, clock.sec * 6.0);
        drawCap(dc);
    }

    // ---------- Géométrie ----------

    function polar(aDeg as Float, r as Float, p as Float) as Graphics.Point2D {
        var a = Math.toRadians(aDeg);
        var sn = Math.sin(a);
        var cs = Math.cos(a);
        return [_cx + sn * r + cs * p, _cy - cs * r + sn * p];
    }

    function shift(pts as Array<Graphics.Point2D>, dx as Float, dy as Float) as Array<Graphics.Point2D> {
        var out = [] as Array<Graphics.Point2D>;
        for (var i = 0; i < pts.size(); i++) {
            out.add([pts[i][0] + dx, pts[i][1] + dy]);
        }
        return out;
    }

    // ---------- Aiguilles acier + insert lumineux ----------

    function handShape(aDeg as Float, len as Float, w as Float) as Array<Graphics.Point2D> {
        return [
            polar(aDeg, -14.0 * _s, 0.0),
            polar(aDeg, len * 0.20, w),
            polar(aDeg, len * 0.78, w * 0.8),
            polar(aDeg, len, 0.0),
            polar(aDeg, len * 0.78, -w * 0.8),
            polar(aDeg, len * 0.20, -w)
        ];
    }

    function drawHand(dc as Dc, aDeg as Float, len as Float, w as Float) as Void {
        var pts = handShape(aDeg, len, w);

        dc.setColor(C_SHADOW, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(shift(pts, 3.0 * _s, 4.0 * _s));

        dc.setColor(C_STEEL, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(pts);
        dc.setColor(C_EDGE, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        for (var i = 0; i < pts.size(); i++) {
            var a = pts[i];
            var b = pts[(i + 1) % pts.size()];
            dc.drawLine(a[0], a[1], b[0], b[1]);
        }

        dc.setColor(C_LUME, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([
            polar(aDeg, len * 0.26, w * 0.45),
            polar(aDeg, len * 0.76, w * 0.38),
            polar(aDeg, len * 0.86, 0.0),
            polar(aDeg, len * 0.76, -w * 0.38),
            polar(aDeg, len * 0.26, -w * 0.45)
        ]);
    }

    function drawSeconds(dc as Dc, aDeg as Float) as Void {
        var a = polar(aDeg, -32.0 * _s, 0.0);
        var b = polar(aDeg, 176.0 * _s, 0.0);
        dc.setColor(C_SEC, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth((1.6 * _s).toNumber());
        dc.drawLine(a[0], a[1], b[0], b[1]);
        dc.setPenWidth(1);
    }

    function drawCap(dc as Dc) as Void {
        dc.setColor(0x5A5E64, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(_cx, _cy, 8 * _s);
        dc.setColor(0xCDD0D5, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(_cx, _cy, 6 * _s);
        dc.setColor(0x787A7E, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(_cx, _cy, 2 * _s);
    }

    // ---------- Veille AMOLED : fond noir, contours seulement (< 10 % de pixels) ----------

    function drawSleep(dc as Dc, hourA as Float, minA as Float) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        for (var i = 0; i < 12; i++) {
            var a = polar(i * 30.0, 165.0 * _s, 0.0);
            var b = polar(i * 30.0, 180.0 * _s, 0.0);
            dc.drawLine(a[0], a[1], b[0], b[1]);
        }
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        var hands = [handShape(hourA, 102.0 * _s, 6.0 * _s), handShape(minA, 160.0 * _s, 5.0 * _s)];
        for (var h = 0; h < 2; h++) {
            var pts = hands[h];
            for (var i = 0; i < pts.size(); i++) {
                var a = pts[i];
                var b = pts[(i + 1) % pts.size()];
                dc.drawLine(a[0], a[1], b[0], b[1]);
            }
        }
        dc.setPenWidth(1);
    }
}
