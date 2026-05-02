from flask import Flask, request, jsonify
from deepface import DeepFace
import os
import uuid

app = Flask(__name__)

@app.route('/analyze', methods=['POST'])
def analyze_emotion():
    if 'image' not in request.files:
        return jsonify({'error': 'Không có ảnh gửi lên'}), 400

    file = request.files['image']
    filename = f"temp_{uuid.uuid4().hex}.jpg"
    file.save(filename)

    try:
        result = DeepFace.analyze(
            img_path=filename,
            actions=['emotion'],
            enforce_detection=False
        )

        if isinstance(result, list):
            result = result[0]

        raw_emotions = result.get('emotion', {})

        # 1. Lấy điểm gốc của 3 cảm xúc
        h_score = float(raw_emotions.get('happy', 0.0))
        s_score = float(raw_emotions.get('sad', 0.0))
        sur_score = float(raw_emotions.get('surprise', 0.0))

        # 2. CHUẨN HÓA TOÁN HỌC (Normalization)
        # Ép 3 điểm số này tự chia lại tỉ lệ để tổng luôn bằng 100%
        total = h_score + s_score + sur_score
        if total > 0:
            h_score = (h_score / total) * 100
            s_score = (s_score / total) * 100
            sur_score = (sur_score / total) * 100
        else:
            h_score, s_score, sur_score = 0, 0, 100 # Chống lỗi chia cho 0

        # 3. LUẬT LOGIC: Ép độ nhạy cho "Ngạc nhiên"
        # Chỉ cần điểm Ngạc nhiên tương đối đạt trên 30% (mới hé miệng), lập tức ghi nhận!
        if sur_score >= 30.0:
            best_emotion = 'surprise'
            confidence = sur_score
        else:
            if h_score > s_score:
                best_emotion = 'happy'
                confidence = h_score
            else:
                best_emotion = 'sad'
                confidence = s_score

        emotion_dict = {
            'happy': 'Vui vẻ',
            'sad': 'Buồn bã',
            'surprise': 'Ngạc nhiên'
        }

        return jsonify({
            'status': 'success',
            'emotion': emotion_dict.get(best_emotion, 'Không rõ'),
            'raw': best_emotion,
            'confidence': round(confidence, 1) # Vẫn làm tròn 1 chữ số
        })

    except Exception as e:
        return jsonify({'error': str(e)}), 500

    finally:
        if os.path.exists(filename):
            os.remove(filename)

if __name__ == '__main__':
    app.run(host='0.0.0.0', port=5000, debug=False)