{
  lib,
  config,
  ...
}: {
  xdg.userDirs = {
    enable = true;
    createDirectories = true;
  };

  xdg.systemDirs.data = [
    "/usr/share"
    "/usr/local/share"
  ];

  xdg.mimeApps = {
    enable = true;

    defaultApplications =
      {
        # File manager
        "inode/directory" = ["org.gnome.Nautilus.desktop"];

        # Text / source code
        "text/plain" = ["org.gnome.TextEditor.desktop"];
        "text/markdown" = ["org.gnome.TextEditor.desktop"];
        "text/x-python" = ["org.gnome.TextEditor.desktop"];
        "text/x-rust" = ["org.gnome.TextEditor.desktop"];
        "application/json" = ["org.gnome.TextEditor.desktop"];
        "application/xml" = ["org.gnome.TextEditor.desktop"];

        # Images
        "image/jpeg" = ["org.gnome.Loupe.desktop"];
        "image/png" = ["org.gnome.Loupe.desktop"];
        "image/gif" = ["org.gnome.Loupe.desktop"];
        "image/webp" = ["org.gnome.Loupe.desktop"];
        "image/bmp" = ["org.gnome.Loupe.desktop"];
        "image/tiff" = ["org.gnome.Loupe.desktop"];
        "image/avif" = ["org.gnome.Loupe.desktop"];

        # Video
        "video/mp4" = ["mpv.desktop"];
        "video/x-matroska" = ["mpv.desktop"];
        "video/webm" = ["mpv.desktop"];
        "video/x-msvideo" = ["mpv.desktop"];
        "video/quicktime" = ["mpv.desktop"];
        "video/mpeg" = ["mpv.desktop"];

        # Audio
        "audio/mpeg" = ["mpv.desktop"];
        "audio/flac" = ["mpv.desktop"];
        "audio/ogg" = ["mpv.desktop"];
        "audio/wav" = ["mpv.desktop"];
        "audio/x-wav" = ["mpv.desktop"];

        # Archives
        "application/zip" = ["org.gnome.FileRoller.desktop"];
        "application/x-tar" = ["org.gnome.FileRoller.desktop"];
        "application/x-7z-compressed" = ["org.gnome.FileRoller.desktop"];
        "application/x-rar" = ["org.gnome.FileRoller.desktop"];
        "application/gzip" = ["org.gnome.FileRoller.desktop"];

        # Browser
        "text/html" = ["org.mozilla.firefox.desktop"];
        "x-scheme-handler/http" = ["org.mozilla.firefox.desktop"];
        "x-scheme-handler/https" = ["org.mozilla.firefox.desktop"];
        "x-scheme-handler/about" = ["org.mozilla.firefox.desktop"];
        "x-scheme-handler/unknown" = ["org.mozilla.firefox.desktop"];
      }
      // lib.optionalAttrs config.nixcfgs.desktop_extras {
        # Images and documents
        "image/svg+xml" = ["ai.storyteller.vectorcraft.desktop"];
        "application/x-photocraft" = ["ai.storyteller.photocraft.desktop"];
        "image/x-psd" = ["ai.storyteller.photocraft.desktop"];
        "image/vnd.adobe.photoshop" = ["ai.storyteller.photocraft.desktop"];
        "application/x-krita" = ["ai.storyteller.photocraft.desktop"];
        "image/openraster" = ["ai.storyteller.photocraft.desktop"];
        "image/x-paintnet" = ["ai.storyteller.photocraft.desktop"];

        # Office documents
        "application/vnd.openxmlformats-officedocument.wordprocessingml.document" = [
          "ai.storyteller.wordcraft.desktop"
        ];
        "application/msword" = [
          "ai.storyteller.wordcraft.desktop"
        ];
        "application/vnd.openxmlformats-officedocument.wordprocessingml.template" = [
          "ai.storyteller.wordcraft.desktop"
        ];
        "application/vnd.oasis.opendocument.text" = [
          "ai.storyteller.wordcraft.desktop"
        ];
        "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet" = [
          "ai.storyteller.gridcraft.desktop"
        ];
        "application/vnd.ms-excel" = [
          "ai.storyteller.gridcraft.desktop"
        ];
        "application/vnd.ms-excel.sheet.macroEnabled.12" = [
          "ai.storyteller.gridcraft.desktop"
        ];
        "application/vnd.oasis.opendocument.spreadsheet" = [
          "ai.storyteller.gridcraft.desktop"
        ];
        "text/csv" = ["ai.storyteller.gridcraft.desktop"];
        "text/tab-separated-values" = ["ai.storyteller.gridcraft.desktop"];
        "application/vnd.openxmlformats-officedocument.presentationml.presentation" = [
          "ai.storyteller.deckcraft.desktop"
        ];
        "application/vnd.openxmlformats-officedocument.presentationml.template" = [
          "ai.storyteller.deckcraft.desktop"
        ];
        "application/vnd.ms-powerpoint" = [
          "ai.storyteller.deckcraft.desktop"
        ];
        "application/vnd.ms-powerpoint.presentation.macroEnabled.12" = [
          "ai.storyteller.deckcraft.desktop"
        ];

        # Documents and drawings
        "application/pdf" = ["ai.storyteller.pdfcraft.desktop"];
        "application/x-deckcraft" = ["ai.storyteller.deckcraft.desktop"];
        "application/rtf" = ["ai.storyteller.wordcraft.desktop"];
        "text/rtf" = ["ai.storyteller.wordcraft.desktop"];
      }
      // lib.optionalAttrs (!config.nixcfgs.desktop_extras) {
        "inode/directory" = ["org.kde.dolphin.desktop"];
        "text/plain" = ["org.kde.kate.desktop"];
        "text/markdown" = ["org.kde.kate.desktop"];
        "text/x-python" = ["org.kde.kate.desktop"];
        "text/x-rust" = ["org.kde.kate.desktop"];
        "application/json" = ["org.kde.kate.desktop"];
        "application/xml" = ["org.kde.kate.desktop"];
        "image/jpeg" = ["org.kde.gwenview.desktop"];
        "image/png" = ["org.kde.gwenview.desktop"];
        "image/gif" = ["org.kde.gwenview.desktop"];
        "image/webp" = ["org.kde.gwenview.desktop"];
        "image/bmp" = ["org.kde.gwenview.desktop"];
        "image/tiff" = ["org.kde.gwenview.desktop"];
        "image/avif" = ["org.kde.gwenview.desktop"];
        "image/svg+xml" = ["org.kde.gwenview.desktop"];
        "application/zip" = ["org.kde.ark.desktop"];
        "application/x-tar" = ["org.kde.ark.desktop"];
        "application/x-7z-compressed" = ["org.kde.ark.desktop"];
        "application/x-rar" = ["org.kde.ark.desktop"];
        "application/gzip" = ["org.kde.ark.desktop"];
        "application/pdf" = ["org.kde.okular.desktop"];
      };
  };
}
