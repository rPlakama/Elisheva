{
  config,
  lib,
  pkgs,
  ...
}:
let
  featureCall = config.features;
  dnsCfg = featureCall.unifiedDNS;
  domain = config.core.domain;
  host = config.core.host;
  meta = svc: if builtins.isInt svc then { } else svc;

  serviceCards = lib.concatStringsSep "\n" (
    lib.mapAttrsToList (
      name: svc:
      let
        info = meta svc;
        desc =
          if (info.description or null) != null then
            info.description
          else
            "Auto-generated link for ${name}";
      in
      ''
        <a class="card" href="https://${name}.${domain}">
          <span class="name">${lib.escapeXML name}</span>
          <span class="desc">${lib.escapeXML desc}</span>
        </a>
      ''
    ) dnsCfg.proxyServices
  );

  dashboardSite = pkgs.writeTextDir "index.html" ''
    <!doctype html>
    <html lang="en">
    <head>
      <meta charset="utf-8">
      <meta name="viewport" content="width=device-width, initial-scale=1">
      <title>${lib.escapeXML host} Dashboard</title>
      <style>
        :root { color-scheme: dark; }
        * { box-sizing: border-box; margin: 0; padding: 0; }
        body {
          min-height: 100vh;
          font-family: system-ui, -apple-system, sans-serif;
          color: #f3f4f6;
          background:
            linear-gradient(rgba(10, 12, 18, 0.72), rgba(10, 12, 18, 0.84)),
            url("https://w.wallhaven.cc/full/8g/wallhaven-8gdpgo.png") center/cover fixed no-repeat;
          padding: 3rem 1.5rem;
        }
        main { max-width: 1100px; margin: 0 auto; }
        h1 { font-size: 1.75rem; font-weight: 600; margin-bottom: 1.5rem; letter-spacing: -0.02em; }
        .grid {
          display: grid;
          grid-template-columns: repeat(auto-fill, minmax(220px, 1fr));
          gap: 1rem;
        }
        .card {
          display: flex;
          flex-direction: column;
          gap: 0.35rem;
          padding: 1.1rem 1.2rem;
          border-radius: 12px;
          text-decoration: none;
          color: inherit;
          background: rgba(24, 28, 38, 0.55);
          border: 1px solid rgba(255, 255, 255, 0.12);
          backdrop-filter: blur(12px);
          transition: transform 0.15s ease, border-color 0.15s ease, background 0.15s ease;
        }
        .card:hover {
          transform: translateY(-2px);
          background: rgba(34, 40, 54, 0.72);
          border-color: rgba(255, 255, 255, 0.28);
        }
        .name { font-weight: 600; font-size: 1.05rem; text-transform: capitalize; }
        .desc { font-size: 0.85rem; color: #9ca3af; }
      </style>
    </head>
    <body>
      <main>
        <h1>${lib.escapeXML host} Dashboard</h1>
        <div class="grid">
          ${serviceCards}
        </div>
      </main>
    </body>
    </html>
  '';
in
{
  options.features.homepage = {
    enable = lib.mkEnableOption "Static Caddy Homepage dashboard";
  };

  config = lib.mkIf featureCall.homepage.enable {
    assertions = [
      {
        assertion = featureCall.unifiedDNS.enable;
        message = "Homepage requires unifiedDNS";
      }
    ];

    features.unifiedDNS.proxyServices.dashboard = {
      icon = "sh-homepage";
      description = "Service dashboard";
      extraConfig = ''
        root * ${dashboardSite}
        file_server
      '';
    };
  };
}
