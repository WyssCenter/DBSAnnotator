Installation
============

DBS Annotator is from the Wyss Center for Bio and Neuroengineering, Massachusetts
General Hospital and Harvard Medical School, and published in the app stores by the
Wyss Center for Bio and Neuroengineering. It is in the Microsoft Store for Windows
and in Google Play for Android, and installs on Linux with one terminal command from
GitHub. macOS and iPadOS are coming. Every platform runs the same application and
writes the same files.

.. raw:: html

   <div class="dbs-dl">
     <div class="dbs-dl-head">
       <img src="_static/app_icon.png" alt="" width="64" height="64">
       <div>
         <div class="dbs-dl-name">DBS Annotator</div>
         <div class="dbs-dl-meta">Wyss Center for Bio and Neuroengineering &middot; Free</div>
       </div>
     </div>
     <a id="dbs-dl-main" class="dbs-dl-main" href="#get-the-app">Download</a>
     <p id="dbs-dl-note" class="dbs-dl-note">Choose your platform below.</p>
     <div class="dbs-dl-label">All platforms</div>
     <div id="get-the-app" class="dbs-dl-grid"></div>
   </div>
   <script>
   (function () {
     var apple = null;
     var platforms = {
       windows: { name: "Windows", store: "Microsoft Store",
         web: "https://apps.microsoft.com/detail/9PD9QFRXZLLL",
         app: "ms-windows-store://pdp/?ProductId=9PD9QFRXZLLL" },
       macos: { name: "macOS", store: "Mac App Store",
         web: apple && "https://apps.apple.com/app/id" + apple,
         app: apple && "macappstore://apps.apple.com/app/id" + apple },
       linux: { name: "Linux", store: "Terminal command", web: "#install-on-linux" },
       ipados: { name: "iPadOS", store: "App Store",
         web: apple && "https://apps.apple.com/app/id" + apple },
       android: { name: "Android", store: "Google Play",
         web: "https://play.google.com/store/apps/details?id=ch.wysscenter.dbsannotator" }
     };

     var grid = document.getElementById("get-the-app");
     Object.keys(platforms).forEach(function (key) {
       var p = platforms[key];
       var el = document.createElement(p.web ? "a" : "span");
       el.className = "dbs-dl-platform" + (p.web ? "" : " is-soon");
       if (p.web) el.href = p.web;
       el.innerHTML = "<strong>" + p.name + "</strong><span>" +
         (p.web ? p.store : "Coming soon") + "</span>";
       grid.appendChild(el);
     });

     var ua = navigator.userAgent;
     var os = /Android/.test(ua) ? "android"
       : /iPad|iPhone/.test(ua) || (/Macintosh/.test(ua) && navigator.maxTouchPoints > 1) ? "ipados"
       : /Windows/.test(ua) ? "windows"
       : /Macintosh/.test(ua) ? "macos"
       : /Linux|X11/.test(ua) ? "linux"
       : null;
     if (!os) return;

     var p = platforms[os];
     var main = document.getElementById("dbs-dl-main");
     var note = document.getElementById("dbs-dl-note");
     if (!p.web) {
       main.textContent = "Coming soon for " + p.name;
       main.removeAttribute("href");
       main.className += " is-soon";
       note.textContent = "Other platforms are available below.";
       return;
     }
     main.textContent = "Download for " + p.name;
     main.href = p.app || p.web;
     if (os === "linux") {
       note.textContent = "Shows the one-line install command.";
     } else if (p.app) {
       note.innerHTML = "Opens the " + p.store + " app. Not opening? " +
         "<a href=\"" + p.web + "\">View it in your browser</a>.";
     } else {
       note.textContent = "Opens " + p.store + ".";
     }
   })();
   </script>

The Download button recognises the device you are reading this on. On Windows it
opens the Microsoft Store app itself, which shows whether DBS Annotator is
already installed and keeps it up to date; on Android the store page opens in
Google Play as usual. On Linux it shows the install command below. To install on
a different device, pick it under *All platforms*.

On the store platforms, installing from the store is the whole procedure: the
store checks the app's signature and installs updates for you. On a computer
managed by your hospital or institution, the store may be blocked; your IT
department can install the app from the same listing. If a link does not open,
search the store for *DBS Annotator*.

.. _install-on-linux:

Install on Linux
----------------

On Linux the app is not in a store. Paste this into a terminal; it downloads the
latest release from
`GitHub <https://github.com/WyssCenter/DBSAnnotator/releases/latest>`_,
unpacks it into your home folder and adds a ``dbs-annotator`` command. It needs no
administrator rights.

.. code-block:: bash

   mkdir -p ~/.local/share/dbs-annotator ~/.local/bin
   curl -fsSL https://github.com/WyssCenter/DBSAnnotator/releases/latest/download/dbs-annotator-linux-x64.tar.gz \
     | tar -xz -C ~/.local/share/dbs-annotator
   ln -sf ~/.local/share/dbs-annotator/dbs_annotator ~/.local/bin/dbs-annotator

Then start it with ``dbs-annotator``. If the shell says the command is not found,
``~/.local/bin`` is not on your ``PATH`` yet: open a new terminal, or run
``~/.local/share/dbs-annotator/dbs_annotator`` directly.

* **Requirements**: a 64-bit (x86-64) desktop with GTK 3, which every mainstream
  desktop distribution already has. The dialog for choosing a folder or a file
  comes from the XDG desktop portal of your session; without it, choosing one
  fails with a message.
* **Updating**: run the same command again. It replaces the program files; your
  sessions and preferences are kept.
* **Uninstalling**: ``rm -rf ~/.local/share/dbs-annotator ~/.local/bin/dbs-annotator``.
  This removes the program only; see :doc:`privacy` for where preferences and the
  working copy are kept.

Where your data goes
--------------------

Visits are saved in the BIDS folder chosen on the Session step: on a computer, a
folder you choose; on a tablet or phone, a folder in the app's own storage.
Reports and zip exports go where you choose, through the platform's own file
picker or share sheet. While you record, the app also keeps a working copy of the
current session inside its own storage, so a crash or a closed window loses
nothing. When you leave a session, the app asks whether to keep that copy or
discard it; it is only ever deleted when you choose to. Preferences (picklists,
paper size, panel order) are stored in the app's own settings folder. Nothing is
uploaded. See :doc:`privacy` for the details.

Building from source
--------------------

To run or modify the code, or to build the app yourself on any platform, see
:doc:`developers`.
