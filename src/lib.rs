//! PengVIn wrapper for the Iron Man mod by kiki & zdix: hands its scripts, models and textures to VISE.

use pengvin_mod::{Host, NativeMod, declare_mod};
use vise_bridge::ViseBridgeMod;

struct IronMan {
    bridge: ViseBridgeMod,
}

impl NativeMod for IronMan {
    fn init(host: Host) -> Result<Self, String> {
        Ok(Self { bridge: ViseBridgeMod::build(host, "iron-man", None, None, Some("scripts"), Some("mods")) })
    }

    fn register(&self, _host: Host) -> Result<(), String> {
        self.bridge.register_bridge();
        Ok(())
    }

    fn shutdown(&self) {
        self.bridge.shutdown_bridge();
    }
}

declare_mod!(IronMan);
