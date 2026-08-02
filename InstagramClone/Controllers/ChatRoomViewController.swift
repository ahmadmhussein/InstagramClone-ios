import UIKit
import MessageKit
import InputBarAccessoryView
import FirebaseFirestore
import FirebaseAuth

// MARK: - Main View Controller (الكلاس الأساسي)
class ChatRoomViewController: MessagesViewController {
    
    var messages: [MessageType] = []
    var receiverID: String?
    let db = Firestore.firestore()
    
    lazy var currentUser: Sender = {
        return Sender(senderId: Auth.auth().currentUser?.uid ?? "unknown_id", displayName: "Me")
    }()
    
    var chatRoomID: String? {
        guard let currentUID = Auth.auth().currentUser?.uid, let receiverUID = receiverID else { return nil }
        return currentUID < receiverUID ? "\(currentUID)_\(receiverUID)" : "\(receiverUID)_\(currentUID)"
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        // ربط المكتبة بالكلاس
        messagesCollectionView.messagesDataSource = self
        messagesCollectionView.messagesLayoutDelegate = self
        messagesCollectionView.messagesDisplayDelegate = self
        messageInputBar.delegate = self
        
        // إخفاء صورة الملف الشخصي بجانب الفقاعات لترتيب الشكل
        if let layout = messagesCollectionView.collectionViewLayout as? MessagesCollectionViewFlowLayout {
            layout.textMessageSizeCalculator.outgoingAvatarSize = .zero
            layout.textMessageSizeCalculator.incomingAvatarSize = .zero
        }
        
        // استدعاء دالة تجهيز شريط الكتابة
        setupInputBar()
        
        loadMessages()
    }
    
    // MARK: - Setup Input Bar (تجهيز شريط الكتابة)
    func setupInputBar() {
        // 1. تجميل صندوق الكتابة (Box)
        messageInputBar.inputTextView.backgroundColor = .systemGray6
        messageInputBar.inputTextView.layer.cornerRadius = 18
        messageInputBar.inputTextView.layer.borderWidth = 1
        messageInputBar.inputTextView.layer.borderColor = UIColor.systemGray4.cgColor
        messageInputBar.inputTextView.textContainerInset = UIEdgeInsets(top: 8, left: 16, bottom: 8, right: 16)
        messageInputBar.inputTextView.placeholder = "اكتب رسالة..."
        
        // إزالة الخط الرمادي الذي يظهر فوق شريط الكتابة أحياناً
        messageInputBar.separatorLine.isHidden = true
        messageInputBar.backgroundView.backgroundColor = .systemBackground

        // 2. تغيير زر الإرسال إلى سهم
        messageInputBar.sendButton.setTitle("", for: .normal)
        let arrowImage = UIImage(systemName: "paperplane.fill")?.withConfiguration(UIImage.SymbolConfiguration(pointSize: 24, weight: .regular))
        messageInputBar.sendButton.setImage(arrowImage, for: .normal)
        messageInputBar.sendButton.tintColor = .systemBlue
        messageInputBar.sendButton.setSize(CGSize(width: 40, height: 40), animated: false)
    }
    
    // MARK: - Firebase Fetching (جلب البيانات)
    func loadMessages() {
        guard let roomID = chatRoomID else { return }
        
        db.collection("chats").document(roomID).collection("messages")
            .order(by: "timestamp", descending: false)
            .addSnapshotListener { [weak self] snapshot, error in
                guard let self = self else { return }
                
                if let error = error {
                    print(error.localizedDescription)
                    return
                }
                
                guard let documents = snapshot?.documents else { return }
                
                self.messages = documents.compactMap { doc -> MessageType? in
                    let data = doc.data()
                    guard let text = data["text"] as? String,
                          let senderID = data["senderID"] as? String,
                          let timestamp = data["timestamp"] as? Double else { return nil }
                    
                    let isSender = senderID == self.currentUser.senderId
                    let sender = Sender(senderId: senderID, displayName: isSender ? "Me" : "Receiver")
                    
                    return Message(
                        sender: sender,
                        messageId: doc.documentID,
                        sentDate: Date(timeIntervalSince1970: timestamp),
                        kind: .text(text)
                    )
                }
                
                DispatchQueue.main.async {
                    self.messagesCollectionView.reloadData()
                    // النزول لآخر رسالة تلقائياً عند فتح الشات
                    self.messagesCollectionView.scrollToLastItem(animated: true)
                }
            }
    }
}

// MARK: - MessageKit Extensions (بروتوكولات عرض الرسائل)
extension ChatRoomViewController: MessagesDataSource, MessagesLayoutDelegate, MessagesDisplayDelegate {
    
    var currentSender: SenderType {
        return currentUser
    }
    
    func messageForItem(at indexPath: IndexPath, in messagesCollectionView: MessagesCollectionView) -> MessageType {
        return messages[indexPath.section]
    }
    
    func numberOfSections(in messagesCollectionView: MessagesCollectionView) -> Int {
        return messages.count
    }
    
    // تحديد لون الفقاعات
    func backgroundColor(for message: MessageType, at indexPath: IndexPath, in messagesCollectionView: MessagesCollectionView) -> UIColor {
        // إذا كانت الرسالة من المستخدم الحالي (أزرق)، وإلا (رمادي فاتح)
        return isFromCurrentSender(message: message) ? .systemBlue : .systemGray5
    }
}

// MARK: - InputBar Extension (بروتوكول زر الإرسال)
extension ChatRoomViewController: InputBarAccessoryViewDelegate {
    
    func inputBar(_ inputBar: InputBarAccessoryView, didPressSendButtonWith text: String) {
        guard let roomID = chatRoomID,
              let currentUID = Auth.auth().currentUser?.uid else { return }
        
        // تفريغ حقل النص مباشرة بعد ضغط إرسال
        inputBar.inputTextView.text = ""
        
        let messageData: [String: Any] = [
            "text": text,
            "senderID": currentUID,
            "timestamp": Date().timeIntervalSince1970
        ]
        
        // رفع الرسالة لفايربيز
        db.collection("chats").document(roomID).collection("messages").addDocument(data: messageData) { error in
            if let error = error {
                print(error.localizedDescription)
            }
        }
    }
}
