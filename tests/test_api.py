import unittest
from unittest.mock import Mock, patch
import requests
import psycopg2
from growsight_api import app, is_hottest_zone_question, is_high_risk_count_question


class ApiTests(unittest.TestCase):
    def setUp(self):
        app.config["TESTING"] = True
        self.client = app.test_client()

    def test_question_validation(self):
        for value in ({}, {"question": ""}, {"question": 2}, ["not an object"]):
            self.assertEqual(self.client.post("/ask", json=value).status_code, 400)

    def test_question_routes(self):
        self.assertTrue(is_hottest_zone_question("Which greenhouse zone is hottest?"))
        self.assertTrue(is_high_risk_count_question("How many high-risk batches?"))
        self.assertFalse(is_high_risk_count_question("What is high risk?"))

    @patch("growsight_api.requests.post")
    @patch("growsight_api.get_high_risk_batch_count", return_value=33)
    def test_database_context_is_sent_to_local_model(self, count, post):
        reply = Mock()
        reply.json.return_value = {"response": "33 high-risk batches"}
        post.return_value = reply
        result = self.client.post("/ask", json={"question": "How many high-risk batches?"})
        self.assertEqual(result.status_code, 200)
        self.assertEqual(result.get_json()["answer"], "33 high-risk batches")
        self.assertIn("High-risk batch count: 33", post.call_args.kwargs["json"]["prompt"])
        count.assert_called_once()

    @patch("growsight_api.get_high_risk_batch_count", side_effect=psycopg2.OperationalError("test"))
    def test_database_failure(self, count):
        result = self.client.post("/ask", json={"question": "How many high-risk batches?"})
        self.assertEqual(result.status_code, 503)

    @patch("growsight_api.requests.post", side_effect=requests.exceptions.ConnectionError("test"))
    def test_ollama_unavailable(self, post):
        self.assertEqual(self.client.post("/ask", json={"question": "What is pH?"}).status_code, 502)


if __name__ == "__main__":
    unittest.main()
