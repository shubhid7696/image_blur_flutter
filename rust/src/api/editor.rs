use std::fmt;
use std::sync::LazyLock;

use image_blur::{Editor, Error, Limits, Patch, Stroke, UNDO_LIMIT};

/// Custom handler that keeps native platforms on FRB's background thread pool
/// while running single-threaded WASM tasks on the browser main thread.
#[flutter_rust_bridge::frb(ignore)]
pub static FLUTTER_RUST_BRIDGE_HANDLER: LazyLock<crate::handler::AppHandler> =
    LazyLock::new(crate::handler::create_handler);

#[flutter_rust_bridge::frb(init)]
pub fn init_app() {
    flutter_rust_bridge::setup_default_user_utils();
}

/// Stable error payload crossed over FFI/WASM to Dart.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RustError {
    pub code: String,
    pub message: String,
}

impl fmt::Display for RustError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{}: {}", self.code, self.message)
    }
}

impl std::error::Error for RustError {}

impl From<Error> for RustError {
    fn from(err: Error) -> Self {
        Self {
            code: err.code().to_string(),
            message: err.to_string(),
        }
    }
}

/// Byte and pixel limits for opening an image file.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct RustLimits {
    pub max_input_bytes: u64,
    pub max_pixels: u64,
}

impl From<RustLimits> for Limits {
    fn from(value: RustLimits) -> Self {
        Self {
            max_input_bytes: usize::try_from(value.max_input_bytes).unwrap_or(usize::MAX),
            max_pixels: value.max_pixels,
        }
    }
}

/// A 2D point in image pixel coordinates.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct RustPoint {
    pub x: f32,
    pub y: f32,
}

/// A single brush stroke with blur and/or tint colour.
#[derive(Debug, Clone, PartialEq)]
pub struct RustStroke {
    pub points: Vec<RustPoint>,
    pub radius: f32,
    pub blur: f32,
    pub color_r: u8,
    pub color_g: u8,
    pub color_b: u8,
    pub opacity: f32,
}

impl From<&RustStroke> for Stroke {
    fn from(value: &RustStroke) -> Self {
        Self {
            points: value.points.iter().map(|p| (p.x, p.y)).collect(),
            radius: value.radius,
            blur: value.blur,
            color: [value.color_r, value.color_g, value.color_b],
            opacity: value.opacity,
        }
    }
}

/// A changed rectangle of RGBA pixels returned after an editing operation.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RustPatch {
    pub x: u32,
    pub y: u32,
    pub width: u32,
    pub height: u32,
    pub pixels: Vec<u8>,
}

impl From<Patch> for RustPatch {
    fn from(p: Patch) -> Self {
        Self {
            x: p.x,
            y: p.y,
            width: p.width,
            height: p.height,
            pixels: p.pixels,
        }
    }
}

/// Lightweight metadata snapshot of the current editor state.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct RustEditorMeta {
    pub width: u32,
    pub height: u32,
    pub can_undo: bool,
    pub can_reset: bool,
}

/// Combined patch and editor state returned by mutating operations.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RustEditorUpdate {
    pub patch: RustPatch,
    pub width: u32,
    pub height: u32,
    pub can_undo: bool,
    pub can_reset: bool,
}

/// Stateful opaque image editor handle backed by `image_blur::Editor`.
pub struct RustEditor {
    inner: Editor,
}

impl RustEditor {
    fn state_with(&self, patch: Patch) -> RustEditorUpdate {
        let (width, height) = self.inner.size();
        RustEditorUpdate {
            patch: patch.into(),
            width,
            height,
            can_undo: self.inner.can_undo(),
            can_reset: self.inner.can_reset(),
        }
    }

    pub fn open(bytes: Vec<u8>, limits: Option<RustLimits>) -> Result<RustEditor, RustError> {
        let inner = match limits {
            Some(lim) => Editor::with_limits(&bytes, &lim.into())?,
            None => Editor::new(&bytes)?,
        };
        Ok(Self { inner })
    }

    pub fn from_rgba(
        width: u32,
        height: u32,
        pixels: Vec<u8>,
    ) -> Result<RustEditor, RustError> {
        let inner = Editor::from_rgba(width, height, pixels)?;
        Ok(Self { inner })
    }

    pub fn meta(&self) -> RustEditorMeta {
        let (width, height) = self.inner.size();
        RustEditorMeta {
            width,
            height,
            can_undo: self.inner.can_undo(),
            can_reset: self.inner.can_reset(),
        }
    }

    pub fn frame(&mut self) -> Result<RustEditorUpdate, RustError> {
        let patch = self.inner.frame()?;
        Ok(self.state_with(patch))
    }

    pub fn prepare(&mut self, sigma: f32) -> Result<(), RustError> {
        self.inner.prepare(sigma).map_err(RustError::from)
    }

    pub fn blur(&mut self, sigma: f32) -> Result<RustEditorUpdate, RustError> {
        if !sigma.is_finite() || sigma <= 0.0 || sigma > 100.0 {
            return Err(Error::InvalidSigma.into());
        }
        let (w, h) = self.inner.size();
        // Cover every pixel in the current view from its centre.
        let stroke = Stroke {
            points: vec![(w as f32 * 0.5, h as f32 * 0.5)],
            radius: (w as f32) + (h as f32) + 4.0,
            blur: sigma,
            color: [0, 0, 0],
            opacity: 0.0,
        };
        let patch = self.inner.add_stroke(&stroke)?;
        Ok(self.state_with(patch))
    }

    pub fn add_stroke(&mut self, stroke: RustStroke) -> Result<RustEditorUpdate, RustError> {
        let native: Stroke = (&stroke).into();
        let patch = self.inner.add_stroke(&native)?;
        Ok(self.state_with(patch))
    }

    pub fn add_strokes(&mut self, strokes: Vec<RustStroke>) -> Result<RustEditorUpdate, RustError> {
        if strokes.is_empty() {
            return Ok(self.state_with(Patch::default()));
        }
        if strokes.len() == 1 {
            return self.add_stroke(strokes.into_iter().next().expect("checked len == 1"));
        }
        for (applied, s) in strokes.iter().enumerate() {
            let native: Stroke = s.into();
            if let Err(err) = self.inner.add_stroke(&native) {
                for _ in 0..applied.min(UNDO_LIMIT) {
                    let _ = self.inner.undo();
                }
                return Err(err.into());
            }
        }
        self.frame()
    }

    pub fn rotate(&mut self, clockwise: bool) -> Result<RustEditorUpdate, RustError> {
        let patch = self.inner.rotate(clockwise)?;
        Ok(self.state_with(patch))
    }

    pub fn crop(
        &mut self,
        x: u32,
        y: u32,
        width: u32,
        height: u32,
    ) -> Result<RustEditorUpdate, RustError> {
        let patch = self.inner.crop(x, y, width, height)?;
        Ok(self.state_with(patch))
    }

    pub fn undo(&mut self) -> Result<RustEditorUpdate, RustError> {
        let patch = self.inner.undo()?;
        Ok(self.state_with(patch))
    }

    pub fn reset(&mut self) -> Result<RustEditorUpdate, RustError> {
        let patch = self.inner.reset()?;
        Ok(self.state_with(patch))
    }

    pub fn set_max_layers(&mut self, max_layers: u8) -> Result<RustEditorUpdate, RustError> {
        let patch = self.inner.set_max_layers(max_layers)?;
        Ok(self.state_with(patch))
    }

    pub fn export(&mut self) -> Result<Vec<u8>, RustError> {
        self.inner.export().map_err(RustError::from)
    }
}

/// One-shot whole-image blur preserving input format (PNG, JPEG, or WebP).
pub fn blur_image(bytes: Vec<u8>, sigma: f32) -> Result<Vec<u8>, RustError> {
    image_blur::blur(&bytes, sigma).map_err(RustError::from)
}

/// One-shot raw RGBA blur.
pub fn blur_rgba(
    width: u32,
    height: u32,
    pixels: Vec<u8>,
    sigma: f32,
) -> Result<Vec<u8>, RustError> {
    image_blur::blur_rgba(width, height, pixels, sigma).map_err(RustError::from)
}

/// One-shot brush render preserving input format.
pub fn blur_brush(
    bytes: Vec<u8>,
    strokes: Vec<RustStroke>,
    max_layers: u8,
) -> Result<Vec<u8>, RustError> {
    let converted: Vec<Stroke> = strokes.iter().map(Stroke::from).collect();
    image_blur::blur_brush(&bytes, &converted, max_layers).map_err(RustError::from)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn sample_rgba() -> Vec<u8> {
        let mut pixels = vec![0u8; 16 * 16 * 4];
        let (chunks, _) = pixels.as_chunks_mut::<4>();
        for (i, chunk) in chunks.iter_mut().enumerate() {
            chunk[0] = (i % 256) as u8;
            chunk[1] = 80;
            chunk[2] = 160;
            chunk[3] = 255;
        }
        pixels
    }

    fn dot(x: f32, y: f32) -> RustStroke {
        RustStroke {
            points: vec![RustPoint { x, y }],
            radius: 3.0,
            blur: 0.0,
            color_r: 255,
            color_g: 0,
            color_b: 0,
            opacity: 1.0,
        }
    }

    #[test]
    fn errors_carry_stable_codes() {
        let err = blur_image(b"not-an-image".to_vec(), 2.0).unwrap_err();
        assert_eq!(err.code, "UNSUPPORTED_FORMAT");

        let err = blur_rgba(1, 1, vec![0; 4], 0.0).unwrap_err();
        assert_eq!(err.code, "INVALID_SIGMA");
    }

    #[test]
    fn editor_round_trip_and_undo_reset() {
        let mut ed = RustEditor::from_rgba(16, 16, sample_rgba()).unwrap();
        let initial = ed.frame().unwrap();
        assert_eq!((initial.width, initial.height), (16, 16));
        assert!(!initial.can_undo);
        assert!(!initial.can_reset);

        let after_stroke = ed.add_stroke(dot(8.0, 8.0)).unwrap();
        assert!(after_stroke.can_undo);
        assert!(after_stroke.can_reset);
        assert!(after_stroke.patch.width > 0);

        let after_blur = ed.blur(2.0).unwrap();
        assert_ne!(after_blur.patch.pixels, initial.patch.pixels);

        let after_rotate = ed.rotate(true).unwrap();
        assert_eq!((after_rotate.width, after_rotate.height), (16, 16));

        let after_crop = ed.crop(2, 2, 8, 6).unwrap();
        assert_eq!((after_crop.width, after_crop.height), (8, 6));

        let after_undo = ed.undo().unwrap();
        assert_eq!((after_undo.width, after_undo.height), (16, 16));

        let after_reset = ed.reset().unwrap();
        assert!(!after_reset.can_undo);
        assert!(!after_reset.can_reset);
        assert_eq!(after_reset.patch.pixels, initial.patch.pixels);
    }

    #[test]
    fn blur_rejects_bad_sigma() {
        let mut ed = RustEditor::from_rgba(8, 8, vec![255; 8 * 8 * 4]).unwrap();
        for bad in [0.0, -1.0, 101.0, f32::NAN] {
            let err = ed.blur(bad).unwrap_err();
            assert_eq!(err.code, "INVALID_SIGMA");
        }
    }

    #[test]
    fn add_strokes_rolls_back_on_invalid_second_stroke() {
        let mut ed = RustEditor::from_rgba(16, 16, sample_rgba()).unwrap();
        let bad = RustStroke {
            points: vec![],
            ..dot(1.0, 1.0)
        };
        let err = ed.add_strokes(vec![dot(4.0, 4.0), bad]).unwrap_err();
        assert_eq!(err.code, "INVALID_STROKE");
        assert!(!ed.frame().unwrap().can_reset);
    }
}
