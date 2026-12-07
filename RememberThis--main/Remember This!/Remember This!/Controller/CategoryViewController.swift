//
//  CategoryViewController.swift
//  Remember This!
//
//  Created by Rolan on 11/16/26.
//

import UIKit

/// Category and difficulty picker.
class CategoryViewController: UIViewController {

    
    @IBOutlet weak var difficultySegmentedControl: UISegmentedControl!
    
    var selectedCategory: String = ""
    var selectedGridSize: Int = 6
    
    override func viewDidLoad() {
        super.viewDidLoad()
    title = "Choose Category"

    }
    
    /// Starts a game in the tapped category.
    @IBAction func categoryButtonTapped(_ sender: UIButton) {
        
        guard let category = sender.configuration?.title ?? sender.titleLabel?.text else { return }
        selectedCategory = category
        
        switch difficultySegmentedControl.selectedSegmentIndex {
        case 0: selectedGridSize = 4
        case 1: selectedGridSize = 6
        case 2: selectedGridSize = 8
        default: selectedGridSize = 6
        }
        
        performSegue(withIdentifier: "startGameSegue", sender: self)
    }
    
    
    // MARK: - Navigation

    /// Sends the choices to the game screen.
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if segue.identifier == "startGameSegue" {
            if let gameVC = segue.destination as? GameViewController {
                gameVC.category = selectedCategory
                gameVC.gridSize = selectedGridSize
            }
        }
    }
    

}
