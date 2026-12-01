{
  canal = "unstable";
  arquitectura = "x86_64-linux";

  # Menú de arranque gráfico para la Ally.
  refind = true;
  refindMando = true;

  steamConMillennium = false;

  # Pantalla de inicio de sesión. false permite volver a GDM.
  usarNoctaliaGreeter = true;

  # GNOME queda seleccionado, pero podemos elegir Steam o Umbriel.
  sesionPredeterminada = "gnome";
  inicioAutomaticoSteam = false;

  habilitarUmbriel = true;

  gamescopeForzarComposicion = true;

  navegadorPredeterminado = "firefox";

  # Pantalla integrada de la Ally.
  pantalla = {
    nombre = "eDP-1";
    modo = "1920x1080@120";
    escala = 1.0;
  };
}
