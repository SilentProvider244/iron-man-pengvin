//! PengVIn wrapper for the Iron Man mod by kiki & zdix: hands its scripts, models and textures to VISE and passes the setting from PengVIn's mod menu on to it.

use std::panic::{AssertUnwindSafe, catch_unwind};
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering::Relaxed};

use pengvin_mod::config::ConfigId;
use pengvin_mod::events::EVENT_EXCLUDE_SELF;
use pengvin_mod::{Host, NativeMod, declare_mod};
use vise_bridge::ViseBridgeMod;

/// The script may load after us, so the setting is sent again now and then.
const RESEND_MS: u64 = 2000;

struct IronMan {
    host: Host,
    bridge: ViseBridgeMod,
    police: AtomicBool,
    since_ms: AtomicU64,
}

impl IronMan {
    fn send(&self) {
        let _ = self.host.events().emit(
            "vise:emit_event",
            &payload(self.police.load(Relaxed)),
            EVENT_EXCLUDE_SELF,
        );
    }
}

fn payload(police: bool) -> String {
    format!(r#"{{"name":"ironman:config","payload":{{"police":{police}}}}}"#)
}

unsafe extern "C" fn on_police(user: usize, _: ConfigId, v: bool) {
    if user != 0 {
        let _ = catch_unwind(AssertUnwindSafe(|| {
            // SAFETY: registered with the address of the mod, which outlives its settings.
            let this = unsafe { &*(user as *const IronMan) };
            this.police.store(v, Relaxed);
            this.send();
        }));
    }
}

impl NativeMod for IronMan {
    fn init(host: Host) -> Result<Self, String> {
        Ok(Self {
            host,
            bridge: ViseBridgeMod::build(host, "iron-man", None, None, Some("scripts"), Some("mods")),
            police: AtomicBool::new(true),
            since_ms: AtomicU64::new(RESEND_MS),
        })
    }

    fn register(&self, host: Host) -> Result<(), String> {
        let cfg = host.config();
        if let Some(id) = cfg.register_bool(
            "police",
            "Police react to Iron Man",
            "Your repulsors, laser, missiles and punches count as yours, so they can bring you a wanted level.",
            true,
            Some(on_police),
            std::ptr::from_ref(self) as usize,
        ) {
            self.police.store(cfg.get_bool(id), Relaxed);
        }
        self.bridge.register_bridge();
        Ok(())
    }

    fn tick(&self, _frame: u32, dt: f64, player_ready: bool) {
        if !player_ready {
            return;
        }
        let ms = if dt.is_finite() && dt > 0.0 { (dt * 1000.0) as u64 } else { 0 };
        if self.since_ms.fetch_add(ms, Relaxed) + ms >= RESEND_MS {
            self.since_ms.store(0, Relaxed);
            self.send();
        }
    }

    fn shutdown(&self) {
        self.bridge.shutdown_bridge();
    }
}

declare_mod!(IronMan);

#[cfg(test)]
mod tests {
    #[test]
    fn payload_is_what_the_script_reads() {
        assert_eq!(super::payload(true), r#"{"name":"ironman:config","payload":{"police":true}}"#);
        assert_eq!(super::payload(false), r#"{"name":"ironman:config","payload":{"police":false}}"#);
    }
}
