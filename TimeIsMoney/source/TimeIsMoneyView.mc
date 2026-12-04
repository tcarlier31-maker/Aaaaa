import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Weather;
import Toybox.WatchUi;

// Cadran "Time Is Money" : cadran blanc, chiffres romains rayonnants, aiguilles glaive bleuies et tag rouge au centre.
// Tout est dessiné en vecteurs, donc ça s'adapte à la résolution.
class TimeIsMoneyView extends WatchUi.WatchFace {

    // Couleurs
    const C_DIAL  = 0xF4F4F0;
    const C_INK   = 0x111111;
    const C_RED   = 0xE0261E;
    const C_BLUE  = 0x1C2E8C;
    const C_GREY  = 0x8A8A8A;

    // Chiffres romains, de XII à XI
    const NUMERALS = ["XII", "I", "II", "III", "IIII", "V", "VI", "VII", "VIII", "IX", "X", "XI"];

    // Lettres du tag : liste de polylignes, coordonnées dans une grille 10 x 14
    const GLYPHS = {
        "T" => [[0, 1, 10, 0], [5, 0, 5, 14]],
        "I" => [[1, 0, 9, 0], [5, 0, 5, 14], [1, 14, 9, 14]],
        "M" => [[0, 14, 1, 0, 5, 9, 9, 0, 10, 14]],
        "E" => [[10, 0, 1, 0, 1, 14, 10, 14], [1, 7, 8, 7]],
        "S" => [[10, 1, 3, 0, 0, 4, 9, 8, 10, 12, 7, 14, 0, 13]],
        "O" => [[3, 0, 7, 0, 10, 4, 10, 10, 7, 14, 3, 14, 0, 10, 0, 4, 3, 0]],
        "N" => [[0, 14, 0, 0, 10, 14, 10, 0]],
        "Y" => [[0, 0, 5, 7, 10, 0], [5, 7, 5, 14]]
    };

    var _isAwake as Boolean = true;
    var _s as Float = 1.0;      // facteur d'échelle (référence 390 px)
    var _cx as Float = 195.0;
    var _cy as Float = 195.0;
    var _serif as WatchUi.FontResource or Null = null;

    function initialize() {
        WatchFace.initialize();
    }

    function onLayout(dc as Dc) as Void {
        _s = dc.getWidth() / 390.0;
        _cx = dc.getWidth() / 2.0;
        _cy = dc.getHeight() / 2.0;
        _serif = WatchUi.loadResource(Rez.Fonts.Serif) as WatchUi.FontResource;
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

        if (!_isAwake) {
            drawSleep(dc, clock);
            return;
        }

        dc.setColor(C_DIAL, C_DIAL);
        dc.clear();

        drawTag(dc);
        drawTrack(dc);
        for (var i = 0; i < 12; i++) {
            drawNumeral(dc, NUMERALS[i], i * 30.0);
        }
        drawInfo(dc);
        drawHands(dc, clock, true);
    }

    // ---------- Géométrie ----------

    // Point à la distance r du centre sur l'angle a (degrés, 0 = midi),
    // décalé de p perpendiculairement (vers la droite pour midi).
    function polar(aDeg as Float, r as Float, p as Float) as Graphics.Point2D {
        var a = Math.toRadians(aDeg);
        var sn = Math.sin(a);
        var cs = Math.cos(a);
        return [_cx + sn * r + cs * p, _cy - cs * r + sn * p];
    }

    function line(dc as Dc, p1 as Graphics.Point2D, p2 as Graphics.Point2D) as Void {
        dc.drawLine(p1[0], p1[1], p2[0], p2[1]);
    }

    // Distance du centre au bord du carré de demi-côté h, sur l'angle a
    function squareR(aDeg as Float, h as Float) as Float {
        var a = Math.toRadians(aDeg);
        var m = Math.sin(a).abs();
        var c = Math.cos(a).abs();
        if (c > m) { m = c; }
        return h / m;
    }

    // ---------- Chemin de fer carré ----------

    function drawTrack(dc as Dc) as Void {
        var hOut = 104.0 * _s;
        var hIn = 94.0 * _s;
        dc.setColor(C_INK, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth((1.5 * _s).toNumber() + 1);
        dc.drawRectangle(_cx - hOut, _cy - hOut, 2 * hOut, 2 * hOut);
        dc.drawRectangle(_cx - hIn, _cy - hIn, 2 * hIn, 2 * hIn);
        dc.setPenWidth(1);
        for (var m = 0; m < 60; m++) {
            var a = m * 6.0;
            line(dc, polar(a, squareR(a, hIn), 0.0), polar(a, squareR(a, hOut), 0.0));
        }
    }

    // ---------- Chiffres romains rayonnants (italiques) ----------

    const SLANT = 0.24; // inclinaison de l'italique (décalage / hauteur)

    // Comme polar(), mais incliné : plus on monte vers le bord, plus on décale
    function ital(aDeg as Float, r as Float, p as Float, r1 as Float) as Graphics.Point2D {
        return polar(aDeg, r, p + (r - r1) * SLANT - 8.0 * _s);
    }

    function drawNumeral(dc as Dc, txt as String, aDeg as Float) as Void {
        var r1 = squareR(aDeg, 104.0 * _s) + 7 * _s;
        var r2 = 179.0 * _s;
        var wI = 10.0 * _s;
        var wV = 25.0 * _s;
        var gap = 3.0 * _s;
        var thick = (8 * _s).toNumber();
        var thin = (3 * _s).toNumber();
        if (thin < 1) { thin = 1; }

        var chars = txt.toCharArray();
        var total = 0.0;
        for (var i = 0; i < chars.size(); i++) {
            total += (chars[i] == 'I' ? wI : wV) + (i > 0 ? gap : 0);
        }

        dc.setColor(C_INK, Graphics.COLOR_TRANSPARENT);
        var x = -total / 2;
        for (var i = 0; i < chars.size(); i++) {
            var ch = chars[i];
            var w = (ch == 'I') ? wI : wV;
            if (ch == 'I') {
                dc.setPenWidth(thick);
                line(dc, ital(aDeg, r1, x + w / 2, r1), ital(aDeg, r2, x + w / 2, r1));
            } else if (ch == 'V') {
                dc.setPenWidth(thick);
                line(dc, ital(aDeg, r2, x, r1), ital(aDeg, r1, x + w / 2, r1));
                dc.setPenWidth(thin);
                line(dc, ital(aDeg, r2, x + w, r1), ital(aDeg, r1, x + w / 2, r1));
            } else {
                dc.setPenWidth(thick);
                line(dc, ital(aDeg, r2, x, r1), ital(aDeg, r1, x + w, r1));
                dc.setPenWidth(thin);
                line(dc, ital(aDeg, r2, x + w, r1), ital(aDeg, r1, x, r1));
            }
            x += w + gap;
        }
        // Empattements haut et bas
        dc.setPenWidth(thin);
        var t = total / 2 + 2 * _s;
        line(dc, ital(aDeg, r1, -t, r1), ital(aDeg, r1, t, r1));
        line(dc, ital(aDeg, r2, -t, r1), ital(aDeg, r2, t, r1));
        dc.setPenWidth(1);
    }

    // ---------- Tag rouge façon Posca, avec coulures ----------

    const C_RED_DARK = 0x7A0C0C;

    // Coulures par lettre : [x, y, longueur] dans la grille 10 x 14
    const DRIPS = {
        "T" => [],
        "I" => [[9, 14, 2]],
        "M" => [[10, 14, 3]],
        "E" => [[1, 14, 2]],
        "S" => [],
        "O" => [],
        "N" => [[0, 14, 3]],
        "Y" => [[5, 14, 2]]
    };

    // Le tag tient dans le carré central.
    function drawTag(dc as Dc) as Void {
        // Ombre rouge sombre décalée, puis rouge vif par-dessus
        for (var pass = 0; pass < 2; pass++) {
            var off = (pass == 0) ? 2.0 * _s : 0.0;
            dc.setColor(pass == 0 ? C_RED_DARK : C_RED, Graphics.COLOR_TRANSPARENT);
            drawWord(dc, "TIME", 2.9, -52.0, off);
            drawWord(dc, "IS", 3.1, 0.0, off);
            drawWord(dc, "MONEY", 2.3, 50.0, off);
        }
    }

    // Écrit un mot centré sur la ligne y (px de référence), incliné de -6°
    function drawWord(dc as Dc, word as String, scale as Float, y as Float, off as Float) as Void {
        var k = scale * _s;
        var letterW = 10.0;
        var gapW = 4.5;
        var chars = word.toCharArray();
        var totalW = (chars.size() * (letterW + gapW) - gapW) * k;
        var pen = (2.6 * k).toNumber();
        var rad = pen / 2.0;
        var ang = Math.toRadians(-6.0);
        var cs = Math.cos(ang);
        var sn = Math.sin(ang);

        for (var i = 0; i < chars.size(); i++) {
            var key = chars[i].toString();
            var strokes = GLYPHS[key] as Array<Array<Number>>;
            var jitter = ((i % 2 == 0) ? -1.0 : 1.0) * k * 0.6;
            var ox = -totalW / 2 + i * (letterW + gapW) * k;
            var oy = y * _s - 7.0 * k + jitter;

            dc.setPenWidth(pen);
            for (var s = 0; s < strokes.size(); s++) {
                var pts = strokes[s];
                var prev = null;
                for (var j = 0; j < pts.size(); j += 2) {
                    var lx = ox + pts[j] * k;
                    var ly = oy + pts[j + 1] * k;
                    var px = _cx + lx * cs - ly * sn + off;
                    var py = _cy + lx * sn + ly * cs + off;
                    dc.fillCircle(px, py, rad);
                    if (prev != null) {
                        dc.drawLine(prev[0], prev[1], px, py);
                    }
                    prev = [px, py];
                }
            }

            // Coulures : tombent à la verticale de l'écran, finies par une goutte
            var drips = DRIPS[key] as Array<Array<Number>>;
            dc.setPenWidth((pen * 0.55).toNumber());
            for (var d = 0; d < drips.size(); d++) {
                var dx = ox + drips[d][0] * k;
                var dy = oy + drips[d][1] * k;
                var qx = _cx + dx * cs - dy * sn + off;
                var qy = _cy + dx * sn + dy * cs + off;
                var ey = qy + drips[d][2] * k;
                dc.drawLine(qx, qy, qx, ey);
                dc.fillCircle(qx, ey, rad * 0.6);
            }
        }
        dc.setPenWidth(1);
    }

    // ---------- Date et température ----------

    // Texte simple, sans cadre
    function drawWindow(dc as Dc, y as Float, txt as String) as Void {
        var font = Graphics.FONT_XTINY;
        dc.setColor(C_INK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, y, font, txt, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Température (police système) + état du ciel en majuscules à empattements
    function drawWeather(dc as Dc, y as Float) as Void {
        var temp = getTemperature();
        var cond = getCondition();
        var f1 = Graphics.FONT_XTINY;
        var f2 = (_serif != null) ? _serif : f1;
        var gap = (cond.length() > 0) ? 8 * _s : 0;
        var w1 = dc.getTextWidthInPixels(temp, f1);
        var w2 = dc.getTextWidthInPixels(cond, f2);
        var x = _cx - (w1 + gap + w2) / 2;
        var mid = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
        dc.setColor(C_INK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, f1, temp, mid);
        dc.drawText(x + w1 + gap, y, f2, cond, mid);
    }

    function drawInfo(dc as Dc) as Void {
        var info = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        var month = (info.month as String).toUpper();
        if (month.length() > 3) {
            month = month.substring(0, 3);
        }
        var date = Lang.format("$1$ $2$ $3$", [info.day_of_week, info.day, month]).toUpper();

        drawWindow(dc, _cy + 82 * _s, date);
        drawWeather(dc, _cy - 82 * _s);
    }

    // État du ciel en un mot court
    function getCondition() as String {
        var cond = Weather.getCurrentConditions();
        if (cond == null || cond.condition == null) {
            return "";
        }
        switch (cond.condition) {
            case Weather.CONDITION_CLEAR:
            case Weather.CONDITION_FAIR:
            case Weather.CONDITION_MOSTLY_CLEAR:
                return "SUN";
            case Weather.CONDITION_PARTLY_CLOUDY:
            case Weather.CONDITION_PARTLY_CLEAR:
            case Weather.CONDITION_THIN_CLOUDS:
                return "PARTLY";
            case Weather.CONDITION_MOSTLY_CLOUDY:
            case Weather.CONDITION_CLOUDY:
                return "CLOUDS";
            case Weather.CONDITION_FOG:
            case Weather.CONDITION_MIST:
            case Weather.CONDITION_HAZY:
            case Weather.CONDITION_HAZE:
                return "FOG";
            case Weather.CONDITION_SNOW:
            case Weather.CONDITION_LIGHT_SNOW:
            case Weather.CONDITION_HEAVY_SNOW:
            case Weather.CONDITION_FLURRIES:
            case Weather.CONDITION_WINTRY_MIX:
            case Weather.CONDITION_RAIN_SNOW:
            case Weather.CONDITION_ICE_SNOW:
                return "SNOW";
            case Weather.CONDITION_THUNDERSTORMS:
            case Weather.CONDITION_SCATTERED_THUNDERSTORMS:
            case Weather.CONDITION_CHANCE_OF_THUNDERSTORMS:
                return "STORM";
            case Weather.CONDITION_WINDY:
                return "WIND";
            case Weather.CONDITION_HAIL:
                return "HAIL";
            default:
                return "RAIN";
        }
    }

    function getTemperature() as String {
        var cond = Weather.getCurrentConditions();
        if (cond == null || cond.temperature == null) {
            return "--°";
        }
        var t = cond.temperature as Numeric;
        if (System.getDeviceSettings().temperatureUnits == System.UNIT_STATUTE) {
            t = t * 9.0 / 5.0 + 32;
        }
        return Math.round(t).toNumber().format("%d") + "°";
    }

    // ---------- Aiguilles glaive ----------

    function drawHands(dc as Dc, clock as System.ClockTime, awake as Boolean) as Void {
        var minA = clock.min * 6.0 + clock.sec * 0.1;
        var hourA = (clock.hour % 12) * 30.0 + clock.min * 0.5;

        drawSword(dc, hourA, 118.0 * _s, 10.0 * _s, awake);
        drawSword(dc, minA, 176.0 * _s, 8.0 * _s, awake);

        if (awake) {
            dc.setColor(C_INK, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(_cx, _cy, 7 * _s);
            dc.setColor(C_GREY, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(_cx, _cy, 2.5 * _s);
        }
    }

    function drawSword(dc as Dc, aDeg as Float, len as Float, w as Float, filled as Boolean) as Void {
        var pts = [
            polar(aDeg, -14.0 * _s, 0.0),
            polar(aDeg, len * 0.38, w),
            polar(aDeg, len, 0.0),
            polar(aDeg, len * 0.38, -w)
        ];
        if (filled) {
            // Ombre portée douce, pour détacher l'aiguille du cadran
            var o = 3.0 * _s;
            dc.setColor(0xB4B4B0, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([
                [pts[0][0] + o, pts[0][1] + o], [pts[1][0] + o, pts[1][1] + o],
                [pts[2][0] + o, pts[2][1] + o], [pts[3][0] + o, pts[3][1] + o]
            ]);
            // Acier poli à facettes : une moitié éclairée, l'autre dans l'ombre
            var base = polar(aDeg, 0.0, 0.0);
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([pts[0], pts[1], pts[2], base]);
            dc.setColor(0xA9AFB8, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([pts[0], pts[3], pts[2], base]);
            // Reflet : fin trait brillant le long de l'arête de la facette claire
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth((2 * _s).toNumber());
            line(dc, polar(aDeg, len * 0.15, w * 0.35), polar(aDeg, len * 0.38, w * 0.75));
            // Contour fin et arête centrale
            dc.setColor(C_INK, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth((1.5 * _s).toNumber() + 1);
            for (var i = 0; i < 4; i++) {
                line(dc, pts[i], pts[(i + 1) % 4]);
            }
            dc.setColor(0x5A606A, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(1);
            line(dc, base, pts[2]);
        } else {
            // Mode veille AMOLED : contour seul pour limiter les pixels allumés
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(2);
            for (var i = 0; i < 4; i++) {
                line(dc, pts[i], pts[(i + 1) % 4]);
            }
            dc.setPenWidth(1);
        }
    }

    // ---------- Mode veille (always-on AMOLED, < 10 % de pixels) ----------

    function drawSleep(dc as Dc, clock as System.ClockTime) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        for (var i = 0; i < 12; i++) {
            var a = i * 30.0;
            line(dc, polar(a, 165.0 * _s, 0.0), polar(a, 180.0 * _s, 0.0));
        }
        dc.setPenWidth(1);
        drawHands(dc, clock, false);
    }
}
