//
//  PostDetailViewController.swift
//  InstagramClone
//
//  Created by Ahmad on 02/08/2026.
//

import UIKit
import FirebaseFirestore
import FirebaseAuth

class PostDetailViewController: UIViewController {
    
    @IBOutlet weak var userProfileImageView: UIImageView!
    @IBOutlet weak var usernameLabel: UILabel!
    @IBOutlet weak var postImageView: UIImageView!
    @IBOutlet weak var likeButton: UIButton!
    @IBOutlet weak var commentButton: UIButton!
    @IBOutlet weak var shareButton: UIButton!
    @IBOutlet weak var likesCountLabel: UILabel!
    @IBOutlet weak var captionLabel: UILabel!
    @IBOutlet weak var timeAgoLabel: UILabel!
    
    var post: Post?
    private let db = Firestore.firestore()
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        populateData()
    }
    
    private func setupUI() {
        userProfileImageView.layer.cornerRadius = userProfileImageView.frame.height / 2
        userProfileImageView.clipsToBounds = true
    }
    
    private func populateData() {
        guard let post = post else { return }
        
        usernameLabel.text = post.username
        captionLabel.text = "\(post.username) \(post.caption)"
        timeAgoLabel.text = post.timeAgo
        likesCountLabel.text = "\(post.likesCount) likes"
        
        let heartIcon = post.isLiked ? "heart.fill" : "heart"
        let heartColor = post.isLiked ? UIColor.systemRed : UIColor.black
        likeButton.setImage(UIImage(systemName: heartIcon), for: .normal)
        likeButton.tintColor = heartColor
        
        if let userUrl = URL(string: post.userImage) {
            URLSession.shared.dataTask(with: userUrl) { [weak self] data, _, _ in
                if let data = data, let image = UIImage(data: data) {
                    DispatchQueue.main.async { self?.userProfileImageView.image = image }
                }
            }.resume()
        }
        
        if let postUrl = URL(string: post.postImage) {
            URLSession.shared.dataTask(with: postUrl) { [weak self] data, _, _ in
                if let data = data, let image = UIImage(data: data) {
                    DispatchQueue.main.async { self?.postImageView.image = image }
                }
            }.resume()
        }
    }
    
    @IBAction func likeButtonTapped(_ sender: UIButton) {
        guard var currentPost = post, let currentUID = Auth.auth().currentUser?.uid else { return }
        
        let postRef = db.collection("posts").document(currentPost.id)
        
        if currentPost.isLiked {
            postRef.updateData([
                "likedBy": FieldValue.arrayRemove([currentUID]),
                "likesCount": FieldValue.increment(Int64(-1))
            ])
            currentPost.isLiked = false
            currentPost.likesCount = "\((Int(currentPost.likesCount) ?? 0) - 1)"
        } else {
            postRef.updateData([
                "likedBy": FieldValue.arrayUnion([currentUID]),
                "likesCount": FieldValue.increment(Int64(1))
            ])
            currentPost.isLiked = true
            currentPost.likesCount = "\((Int(currentPost.likesCount) ?? 0) + 1)"
        }
        
        self.post = currentPost
        let heartIcon = currentPost.isLiked ? "heart.fill" : "heart"
        let heartColor = currentPost.isLiked ? UIColor.systemRed : UIColor.black
        
        UIView.transition(with: likeButton, duration: 0.2, options: .transitionCrossDissolve, animations: {
            self.likeButton.setImage(UIImage(systemName: heartIcon), for: .normal)
            self.likeButton.tintColor = heartColor
            self.likesCountLabel.text = "\(currentPost.likesCount) likes"
        })
    }
    
    @IBAction func commentButtonTapped(_ sender: UIButton) {
        performSegue(withIdentifier: "goToComments", sender: post)
    }
    
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if segue.identifier == "goToComments" {
            if let commentsVC = segue.destination as? CommentsViewController,
               let selectedPost = sender as? Post {
                commentsVC.postID = selectedPost.id
            }
        }
    }
}
