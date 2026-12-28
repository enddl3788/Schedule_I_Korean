using System;
using System.Collections.Generic;
using System.IO;
using Il2CppInterop.Runtime;
using UnityEngine;
using UnityEngine.SceneManagement;
using UnityEngine.TextCore.LowLevel;
#if MELON
using Il2CppTMPro;
#else
using TMPro;
#endif

namespace KoreanTextFixer
{
    // 게임이 켜질 때 TextMeshPro 폰트를 한글 폰트로 바꾼다. 게임 파일을 고치지 않으므로 게임이 업데이트돼도 풀리지 않는다.
    // 게임이 미리 구워 둔 글자는 원본 폰트의 글자 번호를 쓰므로 반드시 비운다. (남겨 두면 E가 C로, 7이 5로 보일 수 있다)
    internal sealed class FontLoader
    {
        public const string FileName = "S1KR_Hangul.ttf";

        // 숫자판, 일본어/중국어 전용, 모양이 중요한 장식용 폰트는 그대로 둔다
        private static readonly string[] Exclude = { "fs-sevegment", "NotoSansJP", "NotoSansSC", "ResourceHanRounded", "Handlee", "VPPixel" };
        // 장면이 바뀐 뒤 폰트를 찾는 시점(초). 매 프레임 찾으면 끊긴다
        private static readonly float[] Delays = { 0f, 1f, 5f };

        private readonly string _file;
        private readonly HashSet<int> _done = new HashSet<int>();
        private string _path;
        private int _scene = int.MinValue;
        private int _step = Delays.Length;
        private float _since;
        private bool _dead;

        public FontLoader(string langDir)
        {
            _file = Path.Combine(langDir, FileName);
            if (!File.Exists(_file)) { _dead = true; ModLog.Warn("font file not found: " + _file); }
        }

        public void Tick()
        {
            if (_dead) return;
            try
            {
                int key = SceneManager.GetActiveScene().handle * 31 + SceneManager.sceneCount;
                if (key != _scene) { _scene = key; _step = 0; _since = Time.unscaledTime; }
                if (_step >= Delays.Length || Time.unscaledTime - _since < Delays[_step]) return;
                _step++;
                if (_path == null && !FindPath()) return;
                Apply();
            }
            catch (Exception e)
            {
                _dead = true;
                ModLog.Error("font loader disabled: " + e);
            }
        }

        // 게임 폴더 경로에 한글이 있어도 열리도록 상대 경로를 먼저 시도한다
        private bool FindPath()
        {
            string rel = Path.GetRelativePath(Directory.GetCurrentDirectory(), _file).Replace('\\', '/');
            foreach (string p in new[] { rel, _file })
            {
                if (FontEngine.LoadFontFace(p) != FontEngineError.Success) continue;
                FontEngine.UnloadFontFace();
                _path = p;
                return true;
            }
            _dead = true;
            ModLog.Error("font file could not be opened: " + _file);
            return false;
        }

        private void Apply()
        {
            var changed = new HashSet<int>();
            foreach (var o in Resources.FindObjectsOfTypeAll(Il2CppType.Of<TMP_FontAsset>()))
            {
                var f = o.TryCast<TMP_FontAsset>();
                if (f == null || !_done.Add(f.GetInstanceID())) continue;
                if (f.atlasPopulationMode != AtlasPopulationMode.Dynamic || IsExcluded(f.name)) continue;
                if (Swap(f)) changed.Add(f.GetInstanceID());
            }
            if (changed.Count == 0) return;

            // 이미 그려진 글자는 비워진 글자판을 가리키므로 다시 그리게 한다
            int texts = 0;
            foreach (var o in Resources.FindObjectsOfTypeAll(Il2CppType.Of<TMP_Text>()))
            {
                var t = o.TryCast<TMP_Text>();
                if (t == null || t.font == null) continue;
                t.havePropertiesChanged = true;
                if (!t.isActiveAndEnabled) continue;
                t.SetAllDirty();
                texts++;
            }
            ModLog.Info("font: " + changed.Count + " fonts switched to " + FileName + ", redrawn=" + texts);
        }

        private bool Swap(TMP_FontAsset f)
        {
            Font oldFont = f.m_SourceFontFile;
            string oldPath = f.m_SourceFontFilePath;
            f.m_SourceFontFile = null;
            f.m_SourceFontFilePath = _path;
            f.isMultiAtlasTexturesEnabled = true;
            f.ClearFontAssetData(false);
            if (f.HasCharacter('가', false, true) && f.HasCharacter('E', false, true)) return true;

            f.m_SourceFontFile = oldFont;
            f.m_SourceFontFilePath = oldPath;
            f.ClearFontAssetData(false);
            ModLog.Warn("font: could not switch " + f.name);
            return false;
        }

        private static bool IsExcluded(string name)
        {
            foreach (string e in Exclude) if (name.IndexOf(e, StringComparison.OrdinalIgnoreCase) >= 0) return true;
            return false;
        }
    }
}
