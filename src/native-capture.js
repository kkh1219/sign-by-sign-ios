import { Capacitor } from '@capacitor/core';
import { Camera, CameraDirection } from '@capacitor/camera';
import { Directory, Filesystem } from '@capacitor/filesystem';
import { Script, TextRecognition } from '@capacitor-mlkit/text-recognition';
import { Language, Translation } from '@capacitor-mlkit/translation';

const photoUrl = uri => Capacitor.convertFileSrc(uri);

export async function captureSign() {
  const photo = await Camera.takePhoto({
    quality: 82,
    width: 1600,
    cameraDirection: CameraDirection.Rear,
  });
  const name = `captures/${crypto.randomUUID()}.jpeg`;
  const { data } = await Filesystem.readFile({ path: photo.uri });
  await Filesystem.writeFile({ path: name, data, directory: Directory.Data, recursive: true });
  const { uri } = await Filesystem.getUri({ path: name, directory: Directory.Data });

  let candidates = [];
  let ocrError = '';
  try {
    const result = await TextRecognition.processImage({ path: uri, script: Script.Korean });
    candidates = [...new Set(result.blocks.flatMap(block =>
      block.lines.map(line => line.text.trim()).filter(value => /[가-힣]/.test(value))
    ))].slice(0, 12);
    if (!candidates.length) ocrError = 'No Korean text was found. You can type the sign manually.';
  } catch (error) {
    ocrError = `Text recognition failed: ${error?.message || 'Unknown error'}`;
  }
  return { imagePath: uri, imageUrl: photoUrl(uri), candidates, ocrError };
}

export async function translateSign(text) {
  const result = await Translation.translate({
    text,
    sourceLanguage: Language.Korean,
    targetLanguage: Language.English,
  });
  return result.text;
}

export async function deleteSignPhoto(uri) {
  const filename = uri.split('/').pop();
  if (!filename) return;
  await Filesystem.deleteFile({ path: `captures/${filename}`, directory: Directory.Data });
}
