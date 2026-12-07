using System;
using System.Collections;
using System.Collections.Generic;
using System.IO;
using DooDesch.Compat;
using MelonLoader;
using Newtonsoft.Json;
using UnityEngine;
using Il2CppScheduleOne.DevUtilities;
using Il2CppScheduleOne.Persistence;
using Dealer = Il2CppScheduleOne.Economy.Dealer;
using NPC = Il2CppScheduleOne.NPCs.NPC;
using NPCEnterableBuilding = Il2CppScheduleOne.Map.NPCEnterableBuilding;
using NPCEvent_StayInBuilding = Il2CppScheduleOne.NPCs.Schedules.NPCEvent_StayInBuilding;
using NPCManager = Il2CppScheduleOne.NPCs.NPCManager;
using StaticDoor = Il2CppScheduleOne.Doors.StaticDoor;

namespace Personify.Editor.World
{
    /// <summary>One town NPC as the Relations map draws it.</summary>
    public sealed class TownNpc
    {
        [JsonProperty("id")] public string Id { get; set; } = "";
        [JsonProperty("name")] public string Name { get; set; } = "";
        [JsonProperty("region")] public string Region { get; set; } = "";
        /// <summary>The building the NPC sleeps in (inside at 3:00 by its schedule), or a dealer's home; null without one.</summary>
        [JsonProperty("home", NullValueHandling = NullValueHandling.Ignore)] public string Home { get; set; }
        /// <summary>Where the NPC is drawn: the home's door, else the door of the building it spends most time in, else where it stood.</summary>
        [JsonProperty("x")] public float X { get; set; }
        [JsonProperty("z")] public float Z { get; set; }
        /// <summary>Ids of the NPCs it is connected to, as the game holds them after loading (the game drops connections across regions).</summary>
        [JsonProperty("conns")] public List<string> Connections { get; set; } = new List<string>();
        /// <summary>File name of its mugshot under World/faces, or null.</summary>
        [JsonProperty("face", NullValueHandling = NullValueHandling.Ignore)] public string Face { get; set; }
    }

    /// <summary>The town's NPCs, their homes and connections, read from the last loaded save.</summary>
    public sealed class TownData
    {
        public const int FormatVersion = 1;

        [JsonProperty("format")] public int Format { get; set; } = FormatVersion;
        [JsonProperty("gameVersion")] public string GameVersion { get; set; } = "";
        [JsonProperty("capturedUtc")] public string CapturedUtc { get; set; } = "";
        [JsonProperty("npcs")] public List<TownNpc> Npcs { get; set; } = new List<TownNpc>();

        public static string File => Path.Combine(WorldData.Dir, "town.json");
        public static string FacesDir => Path.Combine(WorldData.Dir, "faces");

        /// <summary>The last capture, or null when no save was loaded since this version of Personify.</summary>
        public static TownData Load()
        {
            try
            {
                if (!System.IO.File.Exists(File)) { Core.Log?.Msg("[town] no town capture yet (" + File + ")."); return null; }
                var t = JsonConvert.DeserializeObject<TownData>(System.IO.File.ReadAllText(File));
                if (t == null || t.Format != FormatVersion) { Core.Log?.Warning("[town] town.json has another format - load a save to capture it again."); return null; }
                return t;
            }
            catch (Exception e)
            {
                Core.Log?.Error("[town] reading " + File + " failed: " + e.Message);
                return null;
            }
        }
    }

    /// <summary>
    /// Reads every town NPC's home, connections and mugshot out of a loaded save for the Relations map. Packs change
    /// who lives where and who knows whom, so unlike <see cref="WorldCapture"/> this runs on every save load.
    /// </summary>
    public static class TownCapture
    {
        private const int FaceSize = 96;
        // 3:00 in minutes after midnight: the time a resident is home and answers a knock.
        private const int NightMinute = 180;
        private static bool _running;

        public static void OnMainScene()
        {
            if (_running) { Core.Log?.Msg("[town] a capture is already running."); return; }
            MelonCoroutines.Start(Run());
        }

        private static IEnumerator Run()
        {
            _running = true;
            float deadline = Time.realtimeSinceStartup + 300f;
            while (!SaveIsUp())
            {
                if (Time.realtimeSinceStartup > deadline) { Core.Log?.Warning("[town] the save never finished loading - no town capture."); _running = false; yield break; }
                yield return new WaitForSeconds(1f);
            }
            // Pack NPCs and their connections are set up after the load screen; mugshots render during it.
            yield return new WaitForSeconds(10f);

            var town = new TownData { GameVersion = Application.version, CapturedUtc = DateTime.UtcNow.ToString("o") };
            var list = new List<NPC>();
            try
            {
                var reg = NPCManager.NPCRegistry;
                if (reg == null) { Core.Log?.Warning("[town] the NPC registry is missing - no town capture."); _running = false; yield break; }
                var seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
                foreach (var n in reg)
                    if (n != null && !string.IsNullOrWhiteSpace(n.ID) && seen.Add(n.ID)) list.Add(n);
            }
            catch (Exception e) { Core.Log?.Error("[town] listing the NPCs failed: " + e); _running = false; yield break; }

            try { Directory.CreateDirectory(TownData.FacesDir); }
            catch (Exception e) { Core.Log?.Error("[town] creating " + TownData.FacesDir + " failed: " + e.Message); }

            int homes = 0, faces = 0, links = 0, failed = 0;
            for (int i = 0; i < list.Count; i++)
            {
                NPC n = list[i];
                try
                {
                    var t = Read(n);
                    if (t.Home != null) homes++;
                    links += t.Connections.Count;
                    if (WriteFace(n, t.Id)) { t.Face = t.Id + ".png"; faces++; }
                    town.Npcs.Add(t);
                }
                catch (Exception e) { failed++; Core.Log?.Warning($"[town] reading NPC '{SafeId(n)}' failed, it is left off the map: {e.Message}"); }
                if (i % 10 == 9) yield return null;   // mugshot read-backs stall the frame; spread them out
            }
            town.Npcs.Sort((a, b) => string.Compare(a.Name, b.Name, StringComparison.OrdinalIgnoreCase));

            try
            {
                Directory.CreateDirectory(WorldData.Dir);
                File.WriteAllText(TownData.File, JsonConvert.SerializeObject(town, Formatting.Indented));
                Core.Log?.Msg($"[town] captured {town.Npcs.Count} NPC(s): {homes} with a home, {links / 2} connection(s), {faces} mugshot(s), {failed} failed -> {TownData.File}");
            }
            catch (Exception e) { Core.Log?.Error("[town] writing " + TownData.File + " failed: " + e.Message); }
            _running = false;
        }

        private static TownNpc Read(NPC n)
        {
            string name = ((n.FirstName ?? "") + " " + (n.LastName ?? "")).Trim();
            var t = new TownNpc { Id = n.ID, Name = name.Length > 0 ? name : n.ID, Region = n.Region.ToString() };

            NPCEnterableBuilding home = null, longest = null;
            int longestMinutes = -1;
            foreach (NPCEvent_StayInBuilding stay in n.GetComponentsInChildren<NPCEvent_StayInBuilding>(true))
            {
                if (stay == null || !stay.gameObject.activeSelf || stay.Building == null) continue;
                if (stay.Duration > longestMinutes) { longestMinutes = stay.Duration; longest = stay.Building; }
                if (home == null && Covers(stay.StartTime, stay.Duration, NightMinute)) home = stay.Building;
            }
            if (home == null)
            {
                var dealer = n.TryCast<Dealer>();
                if (dealer != null && dealer.Home != null) home = dealer.Home;
            }

            Vector3 at = n.transform.position;
            NPCEnterableBuilding anchor = home ?? longest ?? n.CurrentBuilding;
            if (anchor != null) at = DoorPoint(anchor);
            t.Home = home != null ? BuildingName(home) : null;
            t.X = (float)Math.Round(at.x, 2);
            t.Z = (float)Math.Round(at.z, 2);

            var conns = n.RelationData?.Connections;
            if (conns != null)
                for (int i = 0; i < conns.Count; i++)
                    if (conns[i] != null && !string.IsNullOrEmpty(conns[i].ID) && !t.Connections.Contains(conns[i].ID)) t.Connections.Add(conns[i].ID);
            return t;
        }

        /// <summary>Whether a stay that starts at HHMM <paramref name="start"/> and lasts <paramref name="minutes"/> includes <paramref name="minute"/>.</summary>
        internal static bool Covers(int start, int minutes, int minute)
        {
            int s = start / 100 * 60 + start % 100;
            int e = s + Math.Max(0, minutes);
            return (minute >= s && minute < e) || (minute + 1440 >= s && minute + 1440 < e);
        }

        private static string BuildingName(NPCEnterableBuilding b) => GameCompat.Get<string>(b, "_legacyName", "BuildingName");

        // The same point the schedule map uses for a building: the access point of its first usable door.
        private static Vector3 DoorPoint(NPCEnterableBuilding b)
        {
            var doors = b.Doors;
            StaticDoor door = null;
            for (int i = 0; doors != null && i < doors.Length; i++)
            {
                if (doors[i] == null) continue;
                if (door == null) door = doors[i];
                if (doors[i].Usable) { door = doors[i]; break; }
            }
            if (door == null) return b.transform.position;
            return door.AccessPoint != null ? door.AccessPoint.position : door.transform.position;
        }

        // The mugshot sprite is not CPU-readable, so it is drawn into a render texture and read back.
        private static bool WriteFace(NPC n, string id)
        {
            Sprite sprite = n.MugshotSprite;
            if (sprite == null || sprite.texture == null) return false;
            Texture2D src = sprite.texture;
            Rect r = sprite.textureRect;
            var scale = new Vector2(r.width / src.width, r.height / src.height);
            var offset = new Vector2(r.x / src.width, r.y / src.height);
            RenderTexture rt = RenderTexture.GetTemporary(FaceSize, FaceSize, 0, RenderTextureFormat.ARGB32);
            RenderTexture prev = RenderTexture.active;
            Texture2D read = null;
            try
            {
                Graphics.Blit(src, rt, scale, offset);
                RenderTexture.active = rt;
                read = new Texture2D(FaceSize, FaceSize, TextureFormat.RGBA32, false);
                read.ReadPixels(new Rect(0, 0, FaceSize, FaceSize), 0, 0);
                read.Apply();
                File.WriteAllBytes(Path.Combine(TownData.FacesDir, id + ".png"), ImageConversion.EncodeToPNG(read));
                return true;
            }
            catch (Exception e)
            {
                Core.Log?.Warning($"[town] mugshot of '{id}' could not be saved: {e.Message}");
                return false;
            }
            finally
            {
                RenderTexture.active = prev;
                RenderTexture.ReleaseTemporary(rt);
                if (read != null) UnityEngine.Object.Destroy(read);
            }
        }

        private static bool SaveIsUp()
        {
            if (!PersistentSingleton<LoadManager>.InstanceExists) return false;
            LoadManager lm = PersistentSingleton<LoadManager>.Instance;
            return lm.IsGameLoaded && !lm.IsLoading;
        }

        private static string SafeId(NPC n)
        {
            try { return n?.ID ?? "null"; }
            catch (Exception e) { return "unreadable (" + e.GetType().Name + ")"; }
        }
    }
}
