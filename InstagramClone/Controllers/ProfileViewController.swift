import UIKit
import FirebaseFirestore
import FirebaseAuth
import SideMenu

class ProfileViewController: UIViewController, UICollectionViewDataSource, UICollectionViewDelegate, UICollectionViewDelegateFlowLayout {
    
    @IBOutlet weak var usernameLabel2: UILabel!
    @IBOutlet weak var profileImageView: UIImageView!
    @IBOutlet weak var usernameLabel: UILabel!
    @IBOutlet weak var postsCountLabel: UILabel!
    @IBOutlet weak var collectionView: UICollectionView!
    @IBOutlet weak var descriptionLabel: UILabel!
    
    @IBOutlet weak var followersCountLabel: UILabel!
    @IBOutlet weak var followingCountLabel: UILabel!
    
    var userPosts: [Post] = []
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        collectionView.dataSource = self
        collectionView.delegate = self
        
        let menuIcon = UIImage(systemName: "line.3.horizontal")
        let menuButton = UIBarButtonItem(image: menuIcon, style: .plain, target: self, action: #selector(menuButtonTapped))
        menuButton.tintColor = .black
        self.navigationItem.rightBarButtonItem = menuButton
        
        loadUserDataAndPosts()
    }
    
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        profileImageView.layer.cornerRadius = profileImageView.frame.width / 2
        profileImageView.clipsToBounds = true
    }
    
    @objc @IBAction func menuButtonTapped(_ sender: UIBarButtonItem) {
        guard let menu = storyboard?.instantiateViewController(withIdentifier: "SideMenuID") as? SideMenuNavigationController else { return }
        menu.leftSide = false
        present(menu, animated: true, completion: nil)
    }
    
    private func loadUserDataAndPosts() {
        guard let userID = Auth.auth().currentUser?.uid else { return }
        let db = Firestore.firestore()
        
        db.collection("users").document(userID).getDocument { [weak self] document, error in
            guard let self = self else { return }
            
            var currentUserName = ""
            let currentUserEmail = Auth.auth().currentUser?.email ?? "مستخدم"
            let defaultName = Auth.auth().currentUser?.displayName ?? currentUserEmail.components(separatedBy: "@").first ?? "مستخدم"
            
            if let document = document, document.exists, let data = document.data() {
                currentUserName = data["name"] as? String ?? defaultName
                self.descriptionLabel.text = data["bio"] as? String ?? ""
                
                let followersArray = data["followers"] as? [String] ?? []
                let followingArray = data["following"] as? [String] ?? []
                
                DispatchQueue.main.async {
                    self.followersCountLabel?.text = "\(followersArray.count)"
                    self.followingCountLabel?.text = "\(followingArray.count)"
                }
                
                if let profileImageUrlString = data["profileImageUrl"] as? String, let url = URL(string: profileImageUrlString) {
                    URLSession.shared.dataTask(with: url) { data, response, error in
                        if let data = data, let image = UIImage(data: data) {
                            DispatchQueue.main.async { self.profileImageView.image = image }
                        }
                    }.resume()
                } else {
                    self.profileImageView.image = UIImage(systemName: "person.circle.fill")
                }
            } else {
                currentUserName = defaultName
                self.descriptionLabel.text = ""
                self.profileImageView.image = UIImage(systemName: "person.circle.fill")
                
                DispatchQueue.main.async {
                    self.followersCountLabel?.text = "0"
                    self.followingCountLabel?.text = "0"
                }
            }
            
            self.usernameLabel.text = currentUserName
            self.usernameLabel2.text = currentUserName
            self.fetchUserPosts(with: currentUserName)
        }
    }
    
    private func fetchUserPosts(with username: String) {
        guard let currentUID = Auth.auth().currentUser?.uid else { return }
        let db = Firestore.firestore()
        
        db.collection("posts")
            .whereField("username", isEqualTo: username)
            .getDocuments { [weak self] snapshot, error in
                guard let self = self else { return }
                
                if let error = error {
                    print(error.localizedDescription)
                    return
                }
                
                guard let documents = snapshot?.documents else { return }
                
                self.userPosts = documents.compactMap { doc -> Post? in
                    let data = doc.data()
                    let docId = doc.documentID
                    
                    let username = data["username"] as? String ?? "مستخدم"
                    let userImage = data["userImage"] as? String ?? "person.circle.fill"
                    let postImage = data["postImage"] as? String ?? ""
                    let caption = data["caption"] as? String ?? ""
                    let likesCountInt = data["likesCount"] as? Int ?? 0
                    
                    let likedBy = data["likedBy"] as? [String] ?? []
                    let isLiked = likedBy.contains(currentUID)
                    
                    let timestamp = data["timestamp"] as? Timestamp
                    let date = timestamp?.dateValue() ?? Date()
                    let formatter = RelativeDateTimeFormatter()
                    formatter.unitsStyle = .full
                    let timeAgoString = formatter.localizedString(for: date, relativeTo: Date())
                    
                    return Post(id: docId, username: username, userImage: userImage, postImage: postImage, likesCount: "\(likesCountInt)", caption: caption, timeAgo: timeAgoString, isLiked: isLiked)
                }
                
                DispatchQueue.main.async {
                    self.postsCountLabel.text = "\(self.userPosts.count)"
                    self.collectionView.reloadData()
                }
            }
    }
    
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return userPosts.count
    }
    
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "GridCell", for: indexPath) as! ProfileGridCell
        cell.configure(with: userPosts[indexPath.item].postImage)
        return cell
    }
    
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        let selectedPost = userPosts[indexPath.item]
        performSegue(withIdentifier: "goToPostDetail", sender: selectedPost)
    }
    
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if segue.identifier == "goToPostDetail" {
            if let destVC = segue.destination as? PostDetailViewController,
               let post = sender as? Post {
                destVC.post = post
            }
        }
    }
    
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        let width = (collectionView.frame.width - 4) / 3
        return CGSize(width: width, height: width)
    }
    
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, minimumInteritemSpacingForSectionAt section: Int) -> CGFloat {
        return 2
    }
    
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, minimumLineSpacingForSectionAt section: Int) -> CGFloat {
        return 2
    }
}

class ProfileGridCell: UICollectionViewCell {
    
    @IBOutlet weak var gridImageView: UIImageView!
    
    func configure(with urlString: String) {
        gridImageView.contentMode = .scaleAspectFill
        gridImageView.clipsToBounds = true
        
        if let url = URL(string: urlString) {
            URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
                if let data = data, let image = UIImage(data: data) {
                    DispatchQueue.main.async { self?.gridImageView.image = image }
                }
            }.resume()
        } else {
            gridImageView.image = UIImage(systemName: "photo")
        }
    }
}
