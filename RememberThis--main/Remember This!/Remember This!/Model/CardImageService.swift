//
//  CardImageService.swift
//  Remember This!
//
//  Downloads the pictures for each category from free online APIs.
//  None of these APIs need an account or API key.
//
//    Anime        -> Jikan (MyAnimeList data)   https://jikan.moe
//    TV/Movies    -> TVmaze                     https://www.tvmaze.com/api
//    Video Games  -> FreeToGame                 https://www.freetogame.com/api-doc
//    Sports       -> TheSportsDB                https://www.thesportsdb.com/documentation
//    Food         -> TheMealDB                  https://www.themealdb.com/api.php
//
//  Note: I used Claude (Anthropic's AI assistant) to help write the API code in this file
//  and the loading code in GameViewController.
//

import UIKit

/// Downloads and caches card pictures.
final class CardImageService {

    static let shared = CardImageService()

    enum LoadError: Error {
        case unknownCategory
        case noResults
    }

    /// 15-second timeout.
    nonisolated private static let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        return URLSession(configuration: config)
    }()

    private var imageCache: [URL: UIImage] = [:]

    private var itemCache: [String: [CardItem]] = [:]

    // MARK: - Used by GameViewController

    /// Gets random items for a category.
    func fetchItems(for category: String, count: Int) async throws -> [CardItem] {
        let allItems: [CardItem]

        if let cached = itemCache[category] {
            allItems = cached
        } else {
            let downloaded: [CardItem]
            switch category {
            case "Anime":       downloaded = try await fetchAnime()
            case "TV/Movies":   downloaded = try await fetchTVShows()
            case "Video Games": downloaded = try await fetchVideoGames()
            case "Sports":      downloaded = try await fetchSportsTeams()
            case "Food":        downloaded = try await fetchFood()
            default:            throw LoadError.unknownCategory
            }

            // Keep items with a picture and a unique name.
            var seenNames = Set<String>()
            allItems = downloaded.filter { item in
                item.imageURL != nil && seenNames.insert(item.name).inserted
            }
            guard !allItems.isEmpty else { throw LoadError.noResults }
            itemCache[category] = allItems
        }

        return Array(allItems.shuffled().prefix(count))
    }

    /// Downloads all pictures at once.
    func preloadImages(for items: [CardItem]) async {
        let urls = items
            .compactMap { $0.imageURL }
            .filter { imageCache[$0] == nil }

        await withTaskGroup(of: (URL, UIImage?).self) { group in
            for url in urls {
                group.addTask {
                    (url, await Self.downloadImage(from: url))
                }
            }
            for await (url, image) in group {
                if let image {
                    imageCache[url] = image
                }
            }
        }
    }

    /// A downloaded picture, if any.
    func cachedImage(for url: URL?) -> UIImage? {
        guard let url else { return nil }
        return imageCache[url]
    }

    // MARK: - One function per category

    /// Jikan: top anime.
    private func fetchAnime() async throws -> [CardItem] {
        var items: [CardItem] = []
        for page in 1...2 {
            let response = try await getJSON(
                JikanResponse.self,
                from: "https://api.jikan.moe/v4/top/anime?type=tv&page=\(page)"
            )
            items += response.data.map { anime in
                CardItem(
                    name: anime.titleEnglish ?? anime.title,
                    imageURL: URL(string: anime.images.jpg.imageUrl ?? "")
                )
            }
        }
        return items
    }

    /// TVmaze: top shows.
    private func fetchTVShows() async throws -> [CardItem] {
        let shows = try await getJSON(
            [TVMazeShow].self,
            from: "https://api.tvmaze.com/shows?page=0"
        )
        return shows
            .filter { $0.image?.medium != nil }
            .sorted { ($0.rating?.average ?? 0) > ($1.rating?.average ?? 0) }
            .prefix(60)
            .map { show in
                CardItem(name: show.name, imageURL: URL(string: show.image?.medium ?? ""))
            }
    }

    /// FreeToGame: popular games.
    private func fetchVideoGames() async throws -> [CardItem] {
        let games = try await getJSON(
            [FreeToGameGame].self,
            from: "https://www.freetogame.com/api/games?sort-by=popularity"
        )
        return games.prefix(60).map { game in
            CardItem(name: game.title, imageURL: URL(string: game.thumbnail))
        }
    }

    /// TheSportsDB: team badges.
    /// Free key returns 10 teams per league, so this uses four.
    private func fetchSportsTeams() async throws -> [CardItem] {
        let leagues = ["English_Premier_League", "NBA", "NFL", "MLB"]
        var items: [CardItem] = []
        for league in leagues {
            // If one league fails, skip it and keep going with the others.
            guard let response = try? await getJSON(
                SportsDBResponse.self,
                from: "https://www.thesportsdb.com/api/v1/json/123/search_all_teams.php?l=\(league)"
            ) else { continue }

            items += (response.teams ?? []).map { team in
                CardItem(name: team.strTeam, imageURL: URL(string: team.strBadge ?? ""))
            }
        }
        return items
    }

    /// TheMealDB: meals.
    private func fetchFood() async throws -> [CardItem] {
        let mealCategories = ["Chicken", "Dessert", "Pasta", "Seafood"]
        var items: [CardItem] = []
        for mealCategory in mealCategories {
            // If one category fails, skip it and keep going with the others.
            guard let response = try? await getJSON(
                MealDBResponse.self,
                from: "https://www.themealdb.com/api/json/v1/1/filter.php?c=\(mealCategory)"
            ) else { continue }

            items += (response.meals ?? []).map { meal in
                CardItem(name: meal.strMeal, imageURL: URL(string: meal.strMealThumb))
            }
        }
        return items
    }

    // MARK: - Download helpers

    /// Downloads and decodes JSON.
    private func getJSON<T: Decodable>(_ type: T.Type, from address: String) async throws -> T {
        guard let url = URL(string: address) else { throw URLError(.badURL) }

        let (data, response) = try await Self.session.data(from: url)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }

        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase // "image_url" -> imageUrl
        return try decoder.decode(T.self, from: data)
    }

    /// Downloads and shrinks one picture.
    @concurrent
    nonisolated private static func downloadImage(from url: URL) async -> UIImage? {
        guard let download = try? await session.data(from: url),
              let image = UIImage(data: download.0) else {
            return nil
        }

        // Cards are small, so there's no need to keep full-size pictures in memory.
        let longestSide = max(image.size.width, image.size.height)
        guard longestSide > 0 else { return nil }
        let scale = min(1, 300 / longestSide)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        return image.preparingThumbnail(of: size) ?? image
    }
}

// MARK: - The shape of the JSON each API sends back

private nonisolated struct JikanResponse: Decodable {
    let data: [JikanAnime]
}

private nonisolated struct JikanAnime: Decodable {
    let title: String
    let titleEnglish: String?
    let images: JikanImages
}

private nonisolated struct JikanImages: Decodable {
    let jpg: JikanImageLinks
}

private nonisolated struct JikanImageLinks: Decodable {
    let imageUrl: String?
}

private nonisolated struct TVMazeShow: Decodable {
    let name: String
    let image: TVMazeImage?
    let rating: TVMazeRating?
}

private nonisolated struct TVMazeImage: Decodable {
    let medium: String?
}

private nonisolated struct TVMazeRating: Decodable {
    let average: Double?
}

private nonisolated struct FreeToGameGame: Decodable {
    let title: String
    let thumbnail: String
}

private nonisolated struct SportsDBResponse: Decodable {
    let teams: [SportsDBTeam]?
}

private nonisolated struct SportsDBTeam: Decodable {
    let strTeam: String
    let strBadge: String?
}

private nonisolated struct MealDBResponse: Decodable {
    let meals: [MealDBMeal]?
}

private nonisolated struct MealDBMeal: Decodable {
    let strMeal: String
    let strMealThumb: String
}
