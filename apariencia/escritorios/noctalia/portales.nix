{...}: {
  xdg.portal.config = {
    umbriel = {
      default = [
        "umbriel"
        "gtk"
      ];
      "org.freedesktop.impl.portal.Secret" = "gnome-keyring";
      # El portal GTK no implementa Camera; usar el backend GNOME con PipeWire.
      "org.freedesktop.impl.portal.Camera" = "gnome";
    };
  };
}
