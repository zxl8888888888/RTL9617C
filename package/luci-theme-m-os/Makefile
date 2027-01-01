include $(TOPDIR)/rules.mk

PKG_NAME:=luci-theme-m-os
PKG_VERSION:=1.2.3
PKG_RELEASE:=28
PKG_LICENSE:=Apache-2.0
PKGARCH:=all

include $(INCLUDE_DIR)/package.mk

define Package/luci-theme-m-os
  SECTION:=luci
  CATEGORY:=LuCI
  SUBMENU:=Themes
  TITLE:=m-os universal device console
  DEPENDS:=+luci-base +luci-compat +libuci-lua +rpcd-mod-luci +curl +flock +ip-full +coreutils-timeout
  PKGARCH:=all
endef

define Package/luci-theme-m-os/description
 Independent m-os theme for LuCI. Provides the dashboard and read-only
 status display without model installation restrictions or network hooks.
endef

define Build/Compile
endef

define Package/luci-theme-m-os/conffiles
/etc/config/Apple_ping
endef

define Package/luci-theme-m-os/postinst
#!/bin/sh
[ -n "$${IPKG_INSTROOT}" ] || /etc/init.d/rpcd reload
exit 0
endef

define Package/luci-theme-m-os/install
	$(INSTALL_DIR) $(1) $(1)/etc $(1)/usr $(1)/usr/lib $(1)/usr/lib/lua $(1)/usr/lib/lua/luci
	$(INSTALL_DIR) $(1)/usr/share $(1)/usr/share/ucode $(1)/usr/share/ucode/luci $(1)/usr/share/ucode/luci/template $(1)/usr/share/ucode/luci/template/themes
	$(INSTALL_DIR) $(1)/www $(1)/www/luci-static $(1)/www/luci-static/m-os $(1)/www/luci-static/resources $(1)/www/luci-static/resources/view
	$(INSTALL_DATA) ./root/www/luci-static/m-os/*.css $(1)/www/luci-static/m-os/
	$(INSTALL_DATA) ./root/www/luci-static/m-os/*.js $(1)/www/luci-static/m-os/
	$(INSTALL_DATA) ./root/www/luci-static/m-os/*.png $(1)/www/luci-static/m-os/
	$(INSTALL_DIR) $(1)/www/luci-static/resources/view/m-os
	$(INSTALL_DATA) ./root/www/luci-static/resources/view/m-os/home-mos.js $(1)/www/luci-static/resources/view/m-os/
	$(INSTALL_DIR) $(1)/www/luci-static/resources/icons
	$(INSTALL_DATA) ./root/www/luci-static/resources/icons/*.svg $(1)/www/luci-static/resources/icons/
	$(INSTALL_DIR) $(1)/usr/share/ucode/luci/template/themes/m-os
	$(INSTALL_DATA) ./root/usr/share/ucode/luci/template/themes/m-os/*.ut $(1)/usr/share/ucode/luci/template/themes/m-os/
	$(INSTALL_DIR) $(1)/usr/lib/lua/luci/controller
	$(INSTALL_DATA) ./root/usr/lib/lua/luci/controller/Apple_new.lua $(1)/usr/lib/lua/luci/controller/
	$(INSTALL_DIR) $(1)/usr/lib/lua/luci/model
	$(INSTALL_DATA) ./root/usr/lib/lua/luci/model/Apple_liquid.lua $(1)/usr/lib/lua/luci/model/
	$(INSTALL_DATA) ./root/usr/lib/lua/luci/model/Apple_history.lua $(1)/usr/lib/lua/luci/model/
	$(INSTALL_DIR) $(1)/etc/init.d
	$(INSTALL_BIN) ./root/etc/init.d/Apple-history $(1)/etc/init.d/
	$(INSTALL_DIR) $(1)/etc/config
	$(INSTALL_DATA) ./root/etc/config/Apple_ping $(1)/etc/config/
	$(INSTALL_DIR) $(1)/usr/libexec/rpcd $(1)/usr/share/rpcd/acl.d
	$(INSTALL_BIN) ./root/usr/libexec/rpcd/Apple-sampling $(1)/usr/libexec/rpcd/
	$(INSTALL_DATA) ./root/usr/share/rpcd/acl.d/Apple-sampling.json $(1)/usr/share/rpcd/acl.d/
	$(INSTALL_BIN) ./root/usr/libexec/rpcd/myos-sampling $(1)/usr/libexec/rpcd/
	$(INSTALL_DATA) ./root/usr/share/rpcd/acl.d/myos-sampling.json $(1)/usr/share/rpcd/acl.d/
	$(INSTALL_DIR) $(1)/usr/share/m-os
	$(INSTALL_DATA) ./root/usr/share/m-os/update-ca.pem $(1)/usr/share/m-os/update-ca.pem
	$(INSTALL_DIR) $(1)/etc/Apple-weather
	$(INSTALL_DATA) ./root/etc/Apple-weather/china_admin_divisions.json $(1)/etc/Apple-weather/china_admin_divisions.json
	$(INSTALL_DATA) ./root/etc/Apple-weather/LICENSE $(1)/etc/Apple-weather/LICENSE
	$(INSTALL_DIR) $(1)/etc/uci-defaults
	$(INSTALL_BIN) ./root/etc/uci-defaults/98-prune-themes $(1)/etc/uci-defaults/
	$(INSTALL_BIN) ./root/etc/uci-defaults/99-m-os $(1)/etc/uci-defaults/
endef

$(eval $(call BuildPackage,luci-theme-m-os))
