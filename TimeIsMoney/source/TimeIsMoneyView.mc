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
    const C_NUM   = 0x2B2B2B;   // chiffres : noir adouci
    const C_RED   = 0xD93A1F;
    const C_BLUE  = 0x1C2E8C;
    const C_GREY  = 0x8A8A8A;

    // Chiffres romains, de XII à XI
    const NUMERALS = ["XII", "I", "II", "III", "IIII", "V", "VI", "VII", "VIII", "IX", "X", "XI"];

    // Lettres du tag : liste de polylignes, coordonnées dans une grille 10 x 14
    // Lettres manuscrites (capitales au marqueur), grille ~10 x 14.
    // Les points sont lissés au dessin pour obtenir des courbes naturelles.
    const GLYPHS = {
        "T" => [[0, 2, 4, 1, 11, 0], [5.5, 1, 5, 8, 4.5, 14]],
        "I" => [[2.5, 0, 2.9, 7, 2.3, 14]],
        "M" => [[0, 14, 0.5, 6, 1.5, 0, 5, 9, 8.5, 0, 9.5, 7, 10, 14]],
        "E" => [[9, 0.5, 4, 0, 1, 0.5, 0.5, 7, 1, 13.5, 5, 14, 10, 13], [1, 7, 7, 6.5]],
        "S" => [[9.5, 2, 7, 0, 3, 0.2, 0.5, 3, 2, 6, 8, 8, 10, 11, 7.5, 14, 3, 14, 0, 12]],
        "O" => [[6, 0, 2, 1, 0, 6, 1, 12, 5, 14, 9, 12, 10, 6, 8.5, 1.5, 5, 0.2, 3, 1]],
        "N" => [[0, 14, 0.5, 6, 0, 0, 5, 7, 10, 14, 9.5, 6, 10, 0]],
        "Y" => [[0, 0, 2.5, 5, 5, 7.5, 8, 4, 10, 0], [5, 7.5, 4.8, 11, 4.5, 14]],
        // "1" = grand I à barres (le I de "IS" sur la référence)
        "1" => [[0, 0.8, 4, 0.2, 8, 0], [4, 0.3, 4.3, 7, 3.8, 13.6], [0, 14, 4, 13.6, 8.5, 13.2]]
    };
    const ADV = { "I" => 6.0, "1" => 8.5 };            // largeur par défaut : 11
    // Irrégularités "humaines" par position de lettre : rotation, taille, ligne
    const VAR_ROT = [-4.0, 3.0, -2.0, 5.0, -3.0];
    const VAR_SC  = [1.0, 0.94, 1.07, 0.97, 1.04];
    const VAR_DY  = [0.0, -0.8, 0.6, -0.4, 0.9];

    var _isAwake as Boolean = true;
    var _s as Float = 1.0;      // facteur d'échelle (référence 390 px)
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

        drawTrack(dc);
        for (var i = 0; i < 12; i++) {
            drawNumeral(dc, NUMERALS[i], i * 30.0);
        }
        drawTag(dc);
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

    // ---------- Chiffres romains rayonnants ----------

    const SLANT = 0.0;  // inclinaison de l'italique (décalage / hauteur)

    // Comme polar(), mais incliné : plus on monte vers le bord, plus on décale
    function ital(aDeg as Float, r as Float, p as Float, r1 as Float) as Graphics.Point2D {
        return polar(aDeg, r, p + (r - r1) * SLANT);
    }

    function serif(dc as Dc, aDeg as Float, r as Float, p as Float, sw as Float, r1 as Float) as Void {
        line(dc, ital(aDeg, r, p - sw, r1), ital(aDeg, r, p + sw, r1));
    }

    // Trait aux bouts arrondis : rend les chiffres plus doux
    function softLine(dc as Dc, p1 as Graphics.Point2D, p2 as Graphics.Point2D, pen as Number) as Void {
        dc.setPenWidth(pen);
        line(dc, p1, p2);
        var r = pen / 2.0;
        dc.fillCircle(p1[0], p1[1], r);
        dc.fillCircle(p2[0], p2[1], r);
    }

    function drawNumeral(dc as Dc, txt as String, aDeg as Float) as Void {
        var r1 = squareR(aDeg, 104.0 * _s) + 7 * _s;
        var r2 = 179.0 * _s;
        // Hauteur limitée : chiffres moins allongés
        if (r2 - r1 > 42.0 * _s) { r1 = r2 - 42.0 * _s; }
        var wI = 8.0 * _s;
        var wV = 20.0 * _s;
        var gap = 3.0 * _s;
        var thick = (5 * _s).toNumber();
        var thin = (1.6 * _s).toNumber();
        if (thin < 1) { thin = 1; }

        var chars = txt.toCharArray();
        var total = 0.0;
        for (var i = 0; i < chars.size(); i++) {
            total += (chars[i] == 'I' ? wI : wV) + (i > 0 ? gap : 0);
        }

        dc.setColor(C_NUM, Graphics.COLOR_TRANSPARENT);
        var x = -total / 2;
        for (var i = 0; i < chars.size(); i++) {
            var ch = chars[i];
            var w = (ch == 'I') ? wI : wV;
            if (ch == 'I') {
                softLine(dc, ital(aDeg, r1, x + w / 2, r1), ital(aDeg, r2, x + w / 2, r1), thick);
            } else if (ch == 'V') {
                softLine(dc, ital(aDeg, r2, x, r1), ital(aDeg, r1, x + w / 2, r1), thick);
                dc.setPenWidth(thin);
                line(dc, ital(aDeg, r2, x + w, r1), ital(aDeg, r1, x + w / 2, r1));
            } else {
                softLine(dc, ital(aDeg, r2, x, r1), ital(aDeg, r1, x + w, r1), thick);
                dc.setPenWidth(thin);
                line(dc, ital(aDeg, r2, x + w, r1), ital(aDeg, r1, x, r1));
            }
            // Petits empattements fins aux extrémités de chaque trait
            dc.setPenWidth(thin);
            var sw = 3.0 * _s;
            if (ch == 'I') {
                serif(dc, aDeg, r1, x + w / 2, sw, r1);
                serif(dc, aDeg, r2, x + w / 2, sw, r1);
            } else if (ch == 'V') {
                serif(dc, aDeg, r2, x, sw, r1);
                serif(dc, aDeg, r2, x + w, sw, r1);
            } else {
                serif(dc, aDeg, r2, x, sw, r1);
                serif(dc, aDeg, r2, x + w, sw, r1);
                serif(dc, aDeg, r1, x, sw, r1);
                serif(dc, aDeg, r1, x + w, sw, r1);
            }
            x += w + gap;
        }
        dc.setPenWidth(1);
    }

    // ---------- Tag rouge façon Posca, avec coulures ----------

    const C_RED_DARK = 0x7A0C0C;

    // Coulures par lettre : [x, y, longueur] dans la grille 10 x 14
    const DRIPS = {
        "T" => [], "I" => [], "M" => [], "E" => [], "S" => [],
        "O" => [], "N" => [], "Y" => [], "1" => []
    };

    // Le tag tient dans le carré central.
    function drawTag(dc as Dc) as Void {
        // Marqueur rouge-orangé, à plat, par-dessus le carré comme sur la référence
        dc.setColor(C_RED, Graphics.COLOR_TRANSPARENT);
        drawWord(dc, "TIME", 3.5, -85.0, 0.0);   // calé sur le bord haut du carré
        drawWord(dc, "1S", 3.0, 1.0, 0.0);
        drawWord(dc, "MONEY", 2.9, 85.0, 0.0);   // calé sur le bord bas du carré
    }

    // Lissage de Chaikin : arrondit une polyligne (x0, y0, x1, y1, ...)
    function chaikin(p as Array<Float>) as Array<Float> {
        var n = p.size() / 2;
        if (n < 3) { return p; }
        var out = [p[0], p[1]] as Array<Float>;
        for (var i = 0; i < n - 1; i++) {
            var x0 = p[2 * i];
            var y0 = p[2 * i + 1];
            var x1 = p[2 * i + 2];
            var y1 = p[2 * i + 3];
            out.add(0.75 * x0 + 0.25 * x1); out.add(0.75 * y0 + 0.25 * y1);
            out.add(0.25 * x0 + 0.75 * x1); out.add(0.25 * y0 + 0.75 * y1);
        }
        out.add(p[2 * n - 2]); out.add(p[2 * n - 1]);
        return out;
    }

    // Écrit un mot à la main, centré sur la ligne y (px de référence), penché de -6°
    function drawWord(dc as Dc, word as String, scale as Float, y as Float, off as Float) as Void {
        var k = scale * _s;
        var gapW = 3.5;
        var chars = word.toCharArray();
        var totalW = -gapW;
        for (var i = 0; i < chars.size(); i++) {
            var a = ADV[chars[i].toString()];
            totalW += (a != null ? a : 11.0) + gapW;
        }
        totalW *= k;
        var pen = (3.6 * k).toNumber();
        var rad = pen / 2.0;
        var ang = Math.toRadians(-6.0);
        var cs = Math.cos(ang);
        var sn = Math.sin(ang);

        var ox = -totalW / 2;
        for (var i = 0; i < chars.size(); i++) {
            var key = chars[i].toString();
            var strokes = GLYPHS[key] as Array<Array<Numeric>>;
            var adv = ADV[key];
            if (adv == null) { adv = 11.0; }
            var v = i % 5;
            var ls = VAR_SC[v];
            var lr = Math.toRadians(VAR_ROT[v]);
            var lc = Math.cos(lr);
            var lsn = Math.sin(lr);
            var oy = y * _s + VAR_DY[v] * k;

            // Transforme un point de la grille (u, w) en coordonnées écran
            dc.setPenWidth(pen);
            for (var s = 0; s < strokes.size(); s++) {
                var src = strokes[s];
                var pts = [] as Array<Float>;
                for (var j = 0; j < src.size(); j += 2) {
                    var u = (src[j] - adv / 2) * ls;     // centre de la lettre
                    var w = (src[j + 1] - 7.0) * ls;
                    var lx = ox + (adv / 2 + u * lc - w * lsn) * k;
                    var ly = oy + (u * lsn + w * lc) * k;
                    pts.add(_cx + lx * cs - ly * sn + off);
                    pts.add(_cy + lx * sn + ly * cs + off);
                }
                pts = chaikin(chaikin(pts));
                for (var j = 0; j < pts.size(); j += 2) {
                    dc.fillCircle(pts[j], pts[j + 1], rad);
                    if (j > 0) {
                        dc.drawLine(pts[j - 2], pts[j - 1], pts[j], pts[j + 1]);
                    }
                }
            }

            // Petites coulures de marqueur
            var drips = DRIPS[key] as Array<Array<Numeric>>;
            dc.setPenWidth((pen * 0.55).toNumber());
            for (var d = 0; d < drips.size(); d++) {
                var dx = ox + drips[d][0] * k;
                var dy = oy + (drips[d][1] - 7.0) * ls * k;
                var qx = _cx + dx * cs - dy * sn + off;
                var qy = _cy + dx * sn + dy * cs + off;
                var ey = qy + drips[d][2] * k;
                dc.drawLine(qx, qy, qx, ey);
                dc.fillCircle(qx, ey, rad * 0.6);
            }
            ox += (adv + gapW) * k;
        }
        dc.setPenWidth(1);
    }

    // ---------- Date et température ----------

    // Petit texte discret, police système de la montre (sobre et nette)
    function drawSmall(dc as Dc, y as Float, txt as String) as Void {
        var font = Graphics.FONT_XTINY;
        dc.setColor(C_INK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, y, font, txt, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // 3 premières lettres, sans point d'abréviation
    function short3(v) as String {
        var t = v.toString().toUpper();
        var i = t.find(".");
        if (i != null) { t = t.substring(0, i); }
        return (t.length() > 3) ? t.substring(0, 3) : t;
    }

    function drawInfo(dc as Dc) as Void {
        var info = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        var date = short3(info.day_of_week) + " " + info.day.toString() + " " + short3(info.month);
        var cond = getCondition();
        var top = getTemperature() + (cond.length() > 0 ? " " + cond : "");
        drawSmall(dc, _cy + 37 * _s, date);
        drawSmall(dc, _cy - 34 * _s, top);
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
