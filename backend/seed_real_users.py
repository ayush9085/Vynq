"""Seed realistic Vynk profiles with real internet portrait photos stored in MongoDB."""

import asyncio
import json
import os
import sys
import time
import urllib.parse
import urllib.request
import uuid

import certifi
from bson import Binary
from motor.motor_asyncio import AsyncIOMotorClient

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

from backend.database.models import now_utc
from backend.security import hash_password
from backend.services.mbti_engine import analyze_personality

SEED_PROFILES = [
    {
        "email": "riya.sharma@vynk.app",
        "first_name": "Riya",
        "last_name": "Sharma",
        "username": "riya.sharma",
        "age": 22,
        "gender": "Female",
        "preferred_gender": "Everyone",
        "bio": "Iced latte devotee, indie playlists, and sunset rooftop conversations.",
        "interests": ["coffee", "music", "photography", "travel"],
        "responses": {
            "1": "Exploring a new bookstore cafe with friends, spontaneous photography walks, and live music.",
            "2": "I trust my intuition and discuss ideas with close friends to find an empathetic solution.",
            "3": "Curious, warm, creative people who love deep conversations and spontaneous adventures.",
            "4": "I keep a flexible outline so there is always room for unexpected plans.",
        },
        "pexels_ids": ["30234780", "20636759"],
        "unsplash_query": "young indian woman smiling cafe portrait",
    },
    {
        "email": "kabir.malhotra@vynk.app",
        "first_name": "Kabir",
        "last_name": "Malhotra",
        "username": "kabir_m",
        "age": 24,
        "gender": "Male",
        "preferred_gender": "Everyone",
        "bio": "Product builder by day, film photography and late-night chai runs by night.",
        "interests": ["photography", "coding", "coffee", "movies"],
        "responses": {
            "1": "Quiet mornings with good coffee, editing film photos, and an evening walk in the city.",
            "2": "I step back, analyze the logic objectively, and pick the cleanest long-term strategy.",
            "3": "Independent thinkers with dry humor and genuine curiosity about how things work.",
            "4": "Structured weekday blocks with completely open, spontaneous weekends.",
        },
        "pexels_ids": ["29532873", "4443154"],
        "unsplash_query": "young indian man casual portrait smiling",
    },
    {
        "email": "ananya.verma@vynk.app",
        "first_name": "Ananya",
        "last_name": "Verma",
        "username": "ananyav",
        "age": 21,
        "gender": "Female",
        "preferred_gender": "Everyone",
        "bio": "Design student collecting vinyl records, rainy-day books, and hidden cafes.",
        "interests": ["art", "books", "music", "coffee"],
        "responses": {
            "1": "Sketching in a sunlit cafe, reading poetry, and visiting an indie art gallery.",
            "2": "I reflect privately and follow what aligns with my personal values and feelings.",
            "3": "Gentle, thoughtful souls who listen deeply and appreciate small details.",
            "4": "Gentle routine for art projects, spontaneous whenever inspiration strikes.",
        },
        "pexels_ids": ["30225102", "774909"],
        "unsplash_query": "young woman smiling outdoor natural light portrait",
    },
    {
        "email": "arjun.nair@vynk.app",
        "first_name": "Arjun",
        "last_name": "Nair",
        "username": "arjun.nair",
        "age": 25,
        "gender": "Male",
        "preferred_gender": "Everyone",
        "bio": "Weekend hiker, filter coffee loyalist, and trivia night overthinker.",
        "interests": ["nature", "fitness", "travel", "coffee"],
        "responses": {
            "1": "Early sunrise trail hike with a small group followed by breakfast and coffee.",
            "2": "Calm, structured analysis under pressure; I organize the facts and execute.",
            "3": "Grounded, adventurous people who enjoy meaningful talks and outdoor trips.",
            "4": "Planned ahead on Sunday night so the week runs smoothly.",
        },
        "pexels_ids": ["29094770", "6142944"],
        "unsplash_query": "young man outdoor coffee portrait smiling",
    },
    {
        "email": "meera.kapoor@vynk.app",
        "first_name": "Meera",
        "last_name": "Kapoor",
        "username": "meerakapoor",
        "age": 23,
        "gender": "Female",
        "preferred_gender": "Everyone",
        "bio": "Always down for a spontaneous road trip, street momos, and stargazing.",
        "interests": ["travel", "movies", "cooking", "nature"],
        "responses": {
            "1": "Hosting a dinner party with friends, spontaneous late-night drives, and laughing.",
            "2": "I bounce ideas off people quickly, adapt on the fly, and keep energy high.",
            "3": "Outgoing, witty people who bring excitement and never take life too seriously.",
            "4": "Zero rigid plans — I decide in the moment based on the mood.",
        },
        "pexels_ids": ["31046124", "29215321"],
        "unsplash_query": "smiling indian woman outdoor sunset portrait",
    },
    {
        "email": "rohan.deshmukh@vynk.app",
        "first_name": "Rohan",
        "last_name": "Deshmukh",
        "username": "rohan_d",
        "age": 24,
        "gender": "Male",
        "preferred_gender": "Everyone",
        "bio": "Guitar riffs, Formula 1 Sundays, and trying every ramen spot in town.",
        "interests": ["music", "cooking", "movies", "gaming"],
        "responses": {
            "1": "Jamming on guitar with friends, trying a new restaurant, and watching a thriller.",
            "2": "Practical and fast — I troubleshoot the immediate problem hands-on.",
            "3": "Easygoing, humorous people who love music and spontaneous food runs.",
            "4": "Loose calendar, mostly go-with-the-flow.",
        },
        "pexels_ids": ["10287175", "17847025"],
        "unsplash_query": "young man smiling beach sunglasses portrait",
    },
    {
        "email": "tara.sen@vynk.app",
        "first_name": "Tara",
        "last_name": "Sen",
        "username": "tarasen",
        "age": 22,
        "gender": "Female",
        "preferred_gender": "Everyone",
        "bio": "Psychology nerd, sunrise yoga, and always carrying a film camera.",
        "interests": ["yoga", "books", "photography", "nature"],
        "responses": {
            "1": "Morning yoga, quiet tea on the balcony, and reading deep philosophy essays.",
            "2": "I pause, consider everyone's perspective empathetically, and look for harmony.",
            "3": "Emotionally intelligent, calm people who enjoy deep one-on-one conversations.",
            "4": "Thoughtful weekly intentions with space for quiet reflection.",
        },
        "pexels_ids": [],
        "image_urls": [
            "https://images.unsplash.com/photo-1662850886700-4ec19bd30d11?auto=format&fit=crop&w=720&q=80",
            "https://images.unsplash.com/photo-1612203304476-2ed23c55b5b9?auto=format&fit=crop&w=720&q=80",
        ],
        "unsplash_query": "woman smiling glasses natural portrait",
    },
    {
        "email": "vivaan.joshi@vynk.app",
        "first_name": "Vivaan",
        "last_name": "Joshi",
        "username": "vivaan.j",
        "age": 23,
        "gender": "Male",
        "preferred_gender": "Everyone",
        "bio": "Chess, startup brainstorms, and black coffee without sugar.",
        "interests": ["coding", "books", "fitness", "travel"],
        "responses": {
            "1": "Gym session, reading tech & history essays, and debating big ideas over coffee.",
            "2": "Decisive and strategic — I break problems into systems and optimize fast.",
            "3": "Ambitious, sharp, honest people who challenge my thinking.",
            "4": "Detailed weekly schedule with clear goals and milestones.",
        },
        "pexels_ids": ["30606822"],
        "image_urls": [
            "https://images.unsplash.com/photo-1757744705465-ea08b0ddc38a?auto=format&fit=crop&w=720&q=80",
        ],
        "unsplash_query": "young man confident portrait urban",
    },
    {
        "email": "sana.sheikh@vynk.app",
        "first_name": "Sana",
        "last_name": "Sheikh",
        "username": "sanasheikh",
        "age": 21,
        "gender": "Female",
        "preferred_gender": "Everyone",
        "bio": "Golden hour walks, pastry bakeries, and overanalyzing movie endings.",
        "interests": ["movies", "cooking", "art", "coffee"],
        "responses": {
            "1": "Baking something sweet, going out with close friends, and a cozy movie marathon.",
            "2": "I check in with my heart and talk things through kindly with people I trust.",
            "3": "Kind, expressive, affectionate people who love storytelling.",
            "4": "A little planner list in my notes app, flexible on weekends.",
        },
        "pexels_ids": [],
        "image_urls": [
            "https://images.unsplash.com/photo-1562337404-3044c84ac061?auto=format&fit=crop&w=720&q=80",
            "https://images.unsplash.com/photo-1564564295391-7f24f26f568b?auto=format&fit=crop&w=720&q=80",
        ],
        "unsplash_query": "young woman candid laugh outdoor portrait",
    },
    {
        "email": "devansh.gupta@vynk.app",
        "first_name": "Devansh",
        "last_name": "Gupta",
        "username": "devansh_g",
        "age": 25,
        "gender": "Male",
        "preferred_gender": "Everyone",
        "bio": "Stand-up comedy fan, badminton evenings, and dog-spotting everywhere.",
        "interests": ["pets", "fitness", "movies", "travel"],
        "responses": {
            "1": "Badminton with friends, street food hopping, and a comedy show at night.",
            "2": "Talk it out openly with humor and find common ground quickly.",
            "3": "Fun, expressive, social people who bring warmth into a room.",
            "4": "Calendar for work, totally spontaneous after 6 PM.",
        },
        "pexels_ids": [],
        "image_urls": [
            "https://images.unsplash.com/photo-1741363863033-2d68f0bd9fde?auto=format&fit=crop&w=720&q=80",
            "https://images.unsplash.com/photo-1779281128550-8cc634361a17?auto=format&fit=crop&w=720&q=80",
        ],
        "unsplash_query": "indian man smiling outdoor portrait",
    },
    {
        "email": "kiara.menon@vynk.app",
        "first_name": "Kiara",
        "last_name": "Menon",
        "username": "kiara.m",
        "age": 23,
        "gender": "Female",
        "preferred_gender": "Everyone",
        "bio": "Half coastal soul, half city caffeine addict. Tell me your favorite album.",
        "interests": ["music", "travel", "photography", "yoga"],
        "responses": {
            "1": "Beach sunset walk, playlist curation, and a long dinner with friends.",
            "2": "I listen to both intuition and practical facts before making a balanced call.",
            "3": "Laid-back, creative people with great music taste.",
            "4": "Organized enough to catch flights, spontaneous once I land.",
        },
        "pexels_ids": [],
        "image_urls": [
            "https://images.unsplash.com/photo-1630939687530-241d630735df?auto=format&fit=crop&w=720&q=80",
            "https://images.unsplash.com/photo-1607569708758-0270aa4651bd?auto=format&fit=crop&w=720&q=80",
        ],
        "unsplash_query": "woman smiling sunlight portrait",
    },
    {
        "email": "ishaan.kulkarni@vynk.app",
        "first_name": "Ishaan",
        "last_name": "Kulkarni",
        "username": "ishaan_k",
        "age": 22,
        "gender": "Male",
        "preferred_gender": "Everyone",
        "bio": "Indie sci-fi reader, pour-over coffee geek, and midnight cyclist.",
        "interests": ["books", "coffee", "coding", "nature"],
        "responses": {
            "1": "Long solo cycling route, quiet reading corner, and deep conversation at night.",
            "2": "I analyze root causes logically in solitude before sharing a clear answer.",
            "3": "Thoughtful, curious people who enjoy deep conceptual topics.",
            "4": "I follow inspiration and curiosity rather than strict schedules.",
        },
        "pexels_ids": ["31244754"],
        "image_urls": [
            "https://images.unsplash.com/photo-1774437678715-fb40846dc252?auto=format&fit=crop&w=720&q=80",
        ],
        "unsplash_query": "young man glasses portrait casual",
    },
    {
        "email": "zoya.khan@vynk.app",
        "first_name": "Zoya",
        "last_name": "Khan",
        "username": "zoyakhan",
        "age": 24,
        "gender": "Female",
        "preferred_gender": "Everyone",
        "bio": "Theater nerd, vintage thrift hunter, and always planning the next concert.",
        "interests": ["theater", "music", "art", "travel"],
        "responses": {
            "1": "Live concert or theater show with a lively group and rooftop drinks afterward.",
            "2": "I rally everyone together, share ideas openly, and decide decisively.",
            "3": "Bold, passionate, expressive people who love culture and art.",
            "4": "Always have two trips and three shows booked on my calendar.",
        },
        "pexels_ids": ["29215321"],
        "image_urls": [
            "https://images.unsplash.com/photo-1564564295391-7f24f26f568b?auto=format&fit=crop&w=720&q=80",
        ],
        "unsplash_query": "stylish young woman city portrait",
    },
    {
        "email": "nikhil.rao@vynk.app",
        "first_name": "Nikhil",
        "last_name": "Rao",
        "username": "nikhil_rao",
        "age": 26,
        "gender": "Male",
        "preferred_gender": "Everyone",
        "bio": "Mountain treks, dog dad, and learning to cook spicy Thai curries.",
        "interests": ["pets", "cooking", "nature", "travel"],
        "responses": {
            "1": "Morning walk with my dog, cooking a big meal for friends, and board games.",
            "2": "Patient and practical — I stay calm and look after everyone involved.",
            "3": "Warm, loyal, down-to-earth people who love dogs and good food.",
            "4": "Steady routine during the week, outdoor adventures on Saturday.",
        },
        "pexels_ids": ["30740925"],
        "image_urls": [
            "https://images.unsplash.com/photo-1766162689608-b14a572cf9d4?auto=format&fit=crop&w=720&q=80",
        ],
        "unsplash_query": "smiling man casual sweater portrait",
    },
]


def fetch_url_bytes(url: str) -> bytes | None:
    req = urllib.request.Request(
        url,
        headers={
            "User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36",
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=15) as resp:
            if resp.status == 200:
                data = resp.read()
                if len(data) > 5000 and data.startswith(b"\xff\xd8\xff"):
                    return data
    except Exception:
        pass
    return None


def search_unsplash_urls(query: str, used_urls: set[str], count: int = 2) -> list[str]:
    q = urllib.parse.quote(query)
    api_url = f"https://unsplash.com/napi/search/photos?query={q}&per_page=15"
    req = urllib.request.Request(
        api_url,
        headers={"User-Agent": "Mozilla/5.0"},
    )
    found: list[str] = []
    try:
        with urllib.request.urlopen(req, timeout=15) as resp:
            payload = json.loads(resp.read())
        for item in payload.get("results", []):
            raw_url = (item.get("urls") or {}).get("small", "")
            if not raw_url or "plus.unsplash.com" in raw_url:
                continue
            hi_url = raw_url.replace("w=400", "w=720")
            if hi_url in used_urls:
                continue
            used_urls.add(hi_url)
            found.append(hi_url)
            if len(found) >= count:
                break
    except Exception:
        pass
    return found


async def main() -> None:
    mongodb_url = os.getenv("MONGODB_URL", "mongodb://localhost:27017")
    mongodb_db = os.getenv("MONGODB_DB", "vynk")

    kwargs: dict = {"serverSelectionTimeoutMS": 15000}
    if mongodb_url.startswith("mongodb+srv://") or "tls=true" in mongodb_url.lower():
        kwargs["tlsCAFile"] = certifi.where()

    client = AsyncIOMotorClient(mongodb_url, **kwargs)
    db = client[mongodb_db]
    await client.admin.command("ping")
    print(f"Connected to MongoDB ({mongodb_db})")

    used_unsplash_urls: set[str] = set()
    password_hash = hash_password("VynkSeed2026!")

    created = 0
    updated = 0

    for profile in SEED_PROFILES:
        photo_bytes_list: list[bytes] = []

        # Try verified Pexels IDs & explicit URLs first, then supplement from Unsplash up to 2 photos
        for pid in profile["pexels_ids"]:
            p_url = f"https://images.pexels.com/photos/{pid}/pexels-photo-{pid}.jpeg?auto=compress&cs=tinysrgb&w=720"
            data = fetch_url_bytes(p_url)
            if data:
                photo_bytes_list.append(data)

        for extra_url in profile.get("image_urls", []):
            if len(photo_bytes_list) >= 2:
                break
            data = fetch_url_bytes(extra_url)
            if data:
                photo_bytes_list.append(data)

        needed = max(0, 2 - len(photo_bytes_list))
        if needed > 0:
            for u_url in search_unsplash_urls(
                profile["unsplash_query"], used_unsplash_urls, count=needed + 2
            ):
                data = fetch_url_bytes(u_url)
                if data:
                    photo_bytes_list.append(data)
                if len(photo_bytes_list) >= 2:
                    break

        if not photo_bytes_list:
            print(f"WARNING: could not fetch photos for {profile['username']}, skipping")
            continue

        analysis = analyze_personality(profile["responses"])
        existing = await db.users.find_one({"email": profile["email"]})

        if existing:
            user_id = str(existing["_id"])
            await db.profile_photos.delete_many({"user_id": user_id})
        else:
            ins = await db.users.insert_one(
                {
                    "email": profile["email"],
                    "first_name": profile["first_name"],
                    "last_name": profile["last_name"],
                    "username": profile["username"],
                    "password_hash": password_hash,
                    "age": profile["age"],
                    "gender": profile["gender"],
                    "preferred_gender": profile["preferred_gender"],
                    "min_age": 18,
                    "max_age": 99,
                    "only_real_photos": False,
                    "bio": profile["bio"],
                    "interests": profile["interests"],
                    "responses": profile["responses"],
                    "mbti": analysis["mbti"],
                    "mbti_confidence": analysis["confidence"],
                    "keyword_counts": analysis["keyword_counts"],
                    "axis_scores": analysis["axis_scores"],
                }
            )
            user_id = str(ins.inserted_id)

        photo_ids: list[str] = []
        for idx, raw_bytes in enumerate(photo_bytes_list):
            photo_id = f"{int(time.time() * 1000)}_{idx}_{uuid.uuid4().hex[:6]}"
            await db.profile_photos.insert_one(
                {
                    "photo_id": photo_id,
                    "user_id": user_id,
                    "content_type": "image/jpeg",
                    "data": Binary(raw_bytes),
                    "updated_at": now_utc().isoformat(),
                }
            )
            photo_ids.append(photo_id)

        await db.users.update_one(
            {"_id": existing["_id"] if existing else (await db.users.find_one({"email": profile["email"]}))["_id"]},
            {
                "$set": {
                    "first_name": profile["first_name"],
                    "last_name": profile["last_name"],
                    "username": profile["username"],
                    "age": profile["age"],
                    "gender": profile["gender"],
                    "preferred_gender": profile["preferred_gender"],
                    "bio": profile["bio"],
                    "interests": profile["interests"],
                    "mbti": analysis["mbti"],
                    "mbti_confidence": analysis["confidence"],
                    "photos": photo_ids,
                    "photo_version": photo_ids[0],
                }
            },
        )

        if existing:
            updated += 1
        else:
            created += 1
        print(
            f"{'Updated' if existing else 'Created'} {profile['first_name']} {profile['last_name']} "
            f"(@{profile['username']}, {profile['gender']}, {profile['age']}, {analysis['mbti']}) "
            f"with {len(photo_ids)} real photos"
        )

    client.close()
    print(f"Done! created={created}, updated={updated}")


if __name__ == "__main__":
    asyncio.run(main())
