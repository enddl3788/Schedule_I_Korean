#if !MELON
using System;
using System.IO;
using BepInEx;
using BepInEx.Unity.IL2CPP;
using Il2CppInterop.Runtime.Injection;
using UnityEngine;

namespace KoreanTextFixer
{
    [BepInPlugin("kr.schedule1.textfixer", "Korean Text Fixer", Translator.Version)]
    public class Plugin : BasePlugin
    {
        public override void Load()
        {
            ModLog.Info = s => base.Log.LogInfo(s);
            ModLog.Warn = s => base.Log.LogWarning(s);
            ModLog.Error = s => base.Log.LogError(s);
            try
            {
                string lang = Path.Combine(Paths.GameRootPath, "BepInEx", "Translation", "ko");
                Translator.LoadDictionaries(Path.Combine(lang, "Text"));
                FixerBehaviour.Fonts = new FontLoader(lang);
                ClassInjector.RegisterTypeInIl2Cpp<FixerBehaviour>();
                AddComponent<FixerBehaviour>();
                ModLog.Info("KoreanTextFixer " + Translator.Version + " loaded. entries=" + Translator.Dict.Count);
            }
            catch (Exception e)
            {
                ModLog.Error("KoreanTextFixer init failed: " + e);
            }
        }
    }

    public class FixerBehaviour : MonoBehaviour
    {
        public FixerBehaviour(IntPtr ptr) : base(ptr) { }

        internal static FontLoader Fonts;
        private readonly TextScanner _scanner = new TextScanner();

        public void Update()
        {
            Fonts?.Tick();
            _scanner.Tick();
        }
    }
}
#endif
