package com.jo.selfcontrol.ultimate

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class RouterAdminGuardTest {

    @Test
    fun matchesIspRouterUrlsAndDomains() {
        assertEquals("192.168.1.254", RouterAdminGuard.matchesRouterAdminText("http://192.168.1.254"))
        assertEquals("192.168.1.1", RouterAdminGuard.matchesRouterAdminText("https://192.168.1.1/login"))
        assertEquals("192.168.0.1", RouterAdminGuard.matchesRouterAdminText("192.168.0.1"))
        assertEquals("mafreebox.freebox.fr", RouterAdminGuard.matchesRouterAdminText("http://mafreebox.freebox.fr/#Fbx.os"))
        assertEquals("freebox os", RouterAdminGuard.matchesRouterAdminText("Freebox OS — Connexion"))
        assertEquals("livebox.home", RouterAdminGuard.matchesRouterAdminText("http://livebox.home"))
        assertEquals("gestionbbox.lan", RouterAdminGuard.matchesRouterAdminText("https://gestionbbox.lan/"))
    }

    @Test
    fun allowsPublicWifiPortalsAndNonGatewayIps() {
        assertNull(RouterAdminGuard.matchesRouterAdminText("https://wifi.sncf/portal"))
        assertNull(RouterAdminGuard.matchesRouterAdminText("https://portal.wifirst.net/login"))
        assertNull(RouterAdminGuard.matchesRouterAdminText("Bienvenue sur le Wi-Fi de l'Hôtel"))
        assertNull(RouterAdminGuard.matchesRouterAdminText("http://192.168.1.100:8080"))
        assertNull(RouterAdminGuard.matchesRouterAdminText("http://10.0.0.1/captive"))
    }

    @Test
    fun targetsOnlyCaptivePortalAndBrowsers() {
        assertTrue(RouterAdminGuard.isTargetPackage("com.google.android.captiveportallogin"))
        assertTrue(RouterAdminGuard.isTargetPackage("com.android.captiveportallogin"))
        assertTrue(RouterAdminGuard.isTargetPackage("com.sec.android.app.sbrowser"))
        assertTrue(RouterAdminGuard.isTargetPackage("com.android.chrome"))
        assertFalse(RouterAdminGuard.isTargetPackage("com.android.settings"))
        assertFalse(RouterAdminGuard.isTargetPackage("com.whatsapp"))
    }
}
